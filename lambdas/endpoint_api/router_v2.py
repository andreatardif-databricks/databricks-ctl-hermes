"""Router v2 – API Gateway REST API (AWS_PROXY) integration.

This module replaces router.py (v1), which was designed for HTTP API (payload
format 2.0) using ``rawPath`` and ``requestContext.http.method``.  Router v2
targets the REST API proxy integration format instead, reading ``path`` and
``httpMethod`` from the event.  It also adds base64 body decoding, stage-prefix
stripping, timing-safe auth comparison, and a module-level secret cache to
reduce Secrets Manager calls across warm Lambda invocations.
"""

import json
import os
import hmac
import time
import logging
import base64
from typing import Tuple

import boto3
import bl_texter_simulator.main as bl_texter_simulator
import bl_summaries.main as bl_summaries
import bl_training_final_assessment.main as bl_training_final_assessment
import bl_message_monitoring.main as bl_message_monitoring
import bl_conversation_monitoring.main as bl_conversation_monitoring

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

BASE_URI_PREFIX = "api"

CORS_HEADERS = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
    "Access-Control-Allow-Headers": "*",
}

# Module-level cache for auth secret (survives across warm Lambda invocations)
_auth_secret_cache = {"value": None, "expires_at": 0}
_AUTH_SECRET_TTL = 300  # 5 minutes


def main(event, context):
    """Entry point for API Gateway REST API proxy integration (AWS_PROXY)."""

    # API Gateway proxy event format
    path = event.get("path", "")
    method = event.get("httpMethod", "")

    # Decode body if base64-encoded
    body = event.get("body", "")
    if event.get("isBase64Encoded") and body:
        body = base64.b64decode(body).decode("utf-8")

    # Re-pack event body so downstream handlers always see a decoded string
    event["body"] = body

    workspace = os.getenv("WORKSPACE", "ctl-dev")
    aws_region = os.getenv("AWS_REGION")
    logger.info(f"Workspace: {workspace}")
    logger.info(f"AWS Region: {aws_region}")
    if workspace is None:
        logger.error("WORKSPACE environment variable not set")
        return _response(500, {"message": "WORKSPACE environment variable is not set"})

    session = boto3.session.Session(region_name=aws_region)
    ssm_client = session.client("ssm")

    # Auth — uses SSM path that matches Terraform configuration
    auth_secret_arn = ssm_client.get_parameter(
        Name="/convosim/lambda/router_api_key_arn"
    )["Parameter"]["Value"]

    if not is_authorized(event.get("headers", {}), auth_secret_arn, session):
        return _response(401, {"message": "Unauthorized"})

    # Strip the stage prefix (e.g., /dev) that API Gateway prepends
    stage = event.get("requestContext", {}).get("stage", "")
    if stage and path.startswith(f"/{stage}"):
        path = path[len(f"/{stage}"):]

    # Routing table — same handlers as router.py
    if path == f"/{BASE_URI_PREFIX}/v1/texter_simulator" and method == "POST":
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/texter_simulator")
        return _texter_simulator_handle_v1(event, session)
    elif path.startswith(f"/{BASE_URI_PREFIX}/v2/texter_simulator") and method == "POST":
        logger.info(f"Calling /{BASE_URI_PREFIX}/v2/texter_simulator")
        return _with_cors(bl_texter_simulator.function_handler(event=event, workspace=workspace, aws_region=aws_region))
    elif path.startswith(f"/{BASE_URI_PREFIX}/v1/summary/invocation") and method == "POST":
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/summary/invocation")
        return _with_cors(bl_summaries.function_handler(event=event, workspace=workspace, aws_region=aws_region))
    elif path.startswith(f"/{BASE_URI_PREFIX}/v1/texter_simulator_training") and method == "POST":
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/texter_simulator_training")
        return _with_cors(bl_training_final_assessment.function_handler(event=event, workspace=workspace, aws_region=aws_region))
    elif path.startswith(f"/{BASE_URI_PREFIX}/v1/message_monitoring") and method == "POST":
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/message_monitoring")
        return _with_cors(bl_message_monitoring.function_handler(event=event, workspace=workspace, aws_region=aws_region))
    elif path.startswith(f"/{BASE_URI_PREFIX}/v1/conversation_monitoring") and method == "POST":
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/conversation_monitoring")
        return _with_cors(bl_conversation_monitoring.function_handler(event=event, workspace=workspace, aws_region=aws_region))
    else:
        logger.info(f"Called unknown endpoint: {path}")
        return _response(404, {"message": f'Resource(endpoint: "{path}") Not Found'})


def _response(status_code: int, body: dict) -> dict:
    """Build an API Gateway proxy response with CORS headers."""
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json", **CORS_HEADERS},
        "body": json.dumps(body),
    }


def _with_cors(response: dict) -> dict:
    """Inject CORS headers into a response from a downstream handler."""
    response.setdefault("headers", {}).update(CORS_HEADERS)
    return response


def _texter_simulator_handle_v1(event, session):
    """Dummy response for the texter simulator v1 endpoint."""
    return _response(200, {"message": "Dummy response from v1/texter_simulator!"})


def is_authorized(headers: dict, auth_secret_arn: str, session) -> bool:
    """Check if the request is authorized based on API key token."""
    try:
        username, provided_token = parse_auth_header(headers)
    except ValueError as e:
        logger.error(f"Error parsing credentials: {e}")
        return False

    expected_token = _get_cached_secret(auth_secret_arn, session)

    # Timing-safe comparison
    if not hmac.compare_digest(provided_token, expected_token):
        logger.error("Bearer token mismatch")
        return False

    return True


def _get_cached_secret(secret_arn: str, session) -> str:
    """Retrieve auth secret with module-level caching (5-minute TTL)."""
    now = time.time()
    if _auth_secret_cache["value"] is not None and now < _auth_secret_cache["expires_at"]:
        return _auth_secret_cache["value"]

    asm_client = session.client("secretsmanager")
    secret = asm_client.get_secret_value(SecretId=secret_arn)["SecretString"]
    _auth_secret_cache["value"] = secret
    _auth_secret_cache["expires_at"] = now + _AUTH_SECRET_TTL
    return secret


def parse_auth_header(headers: dict) -> Tuple[str, str]:
    """Parse credentials from the Authorization header."""
    auth_header = headers.get("authorization", headers.get("Authorization", None))
    if not auth_header:
        raise ValueError("No authentication header")

    auth_type = auth_header.split(" ")[0].lower()
    if auth_type == "basic":
        return parse_basic_auth(auth_header)
    elif auth_type == "bearer":
        return parse_bearer_token(auth_header)
    else:
        raise ValueError("Authorization header missing or not Basic/Bearer")


def parse_basic_auth(auth_header: str) -> Tuple[str, str]:
    """Parse credentials from a Basic Auth header."""
    try:
        auth_value = auth_header.split(" ")[1]
        decoded = base64.b64decode(auth_value).decode("utf-8")
        username, password = decoded.split(":")
        return username, password
    except (ValueError, TypeError, base64.binascii.Error) as e:
        raise ValueError("Invalid basic auth credentials") from e


def parse_bearer_token(auth_header: str) -> Tuple[str, str]:
    """Parse credentials from a Bearer token header."""
    try:
        parts = auth_header.split()
        if len(parts) != 2 or parts[0].lower() != "bearer":
            raise ValueError("Invalid Authorization header format")
        token = parts[1]
        return "", token
    except ValueError as e:
        raise ValueError("Invalid bearer token") from e

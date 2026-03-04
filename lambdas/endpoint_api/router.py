"""Router v1 – HTTP API (Function URL / payload format 2.0) entry point.

Extracts ``rawPath`` and ``requestContext.http.method`` from the event,
validates Bearer/Basic auth against Secrets Manager, then delegates to
:mod:`core_router` for routing and dispatch.

Terraform handler: ``router.main``  (ctl-dev, ctl-prod)
"""

import base64
import json
import logging
import os

import boto3

import core_router

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)


def main(event, context):
    path = event.get("rawPath", "")

    workspace = os.getenv("WORKSPACE", "ctl-dev")
    aws_region = os.getenv("AWS_REGION")
    logger.info(f"Workspace: {workspace}")
    logger.info(f"AWS Region: {aws_region}")
    if workspace is None:
        logger.error("WORKSPACE environment variable not set")
        return {
            "statusCode": 500,
            "headers": {"Content-Type": "application/json"},
            "body": "WORKSPACE environment variable is not set",
        }
    session = boto3.session.Session(region_name=aws_region)
    ssm_client = session.client("ssm")

    # Auth
    auth_secret_arn = ssm_client.get_parameter(
        Name=f"/{workspace}/api/v1/router/router_api_key_arn"
    )["Parameter"]["Value"]
    if not is_authorized(event.get("headers", {}), auth_secret_arn, session):
        return {
            "statusCode": 401,
            "headers": {"Content-Type": "application/json"},
            "body": "Unauthorized",
        }

    # --- Body parsing ---
    body = event.get("body", "")
    if not body:
        return {
            "statusCode": 400,
            "headers": {"Content-Type": "application/json"},
            "body": json.dumps({"message": "Request body is missing"}),
        }
    try:
        app_request = json.loads(body)
    except json.JSONDecodeError:
        return {
            "statusCode": 400,
            "headers": {"Content-Type": "application/json"},
            "body": json.dumps({"message": "Invalid JSON in request body"}),
        }

    return core_router.dispatch(
        path=path,
        app_request=app_request,
        workspace=workspace,
        aws_region=aws_region,
        ssm_style="v1",
    )


# ---------------------------------------------------------------------------
# Auth (v1-specific — API Gateway API Keys handle auth for v2)
# ---------------------------------------------------------------------------


def is_authorized(headers, auth_secret_arn, session):
    """Check if the request is authorized based on api key token."""
    try:
        username, provided_token = parse_auth_header(headers)
    except ValueError as e:
        logger.error(f"Error parsing credentials: {e}")
        return False
    asm_client = session.client("secretsmanager")
    token = asm_client.get_secret_value(SecretId=auth_secret_arn)["SecretString"]
    if provided_token != token:
        logger.error("Bearer token mismatch")
        return False
    return True


def parse_auth_header(headers) -> tuple[str, str]:
    """Parse the credentials from the headers based on the Auth scheme."""
    auth_header = headers.get("authorization", headers.get("Authorization", None))
    if not auth_header:
        raise ValueError("No authentication header")

    auth_type = auth_header.split(" ")[0].lower()
    if auth_header and auth_type == "basic":
        username, password = parse_basic_auth(auth_header)
        return username, password
    if auth_header and auth_type == "bearer":
        return parse_bearer_token(auth_header)
    raise ValueError("Authorization header missing or not Basic")


def parse_basic_auth(auth_header) -> tuple[str, str]:
    """Parse the credentials from the headers based on the Basic Auth scheme."""
    try:
        auth_value = auth_header.split(" ")[1]
        decoded = base64.b64decode(auth_value).decode("utf-8")
        username, password = decoded.split(":")
        return username, password
    except (ValueError, TypeError, base64.binascii.Error) as e:
        raise ValueError("Invalid basic auth credentials") from e


def parse_bearer_token(auth_header) -> tuple[str, str]:
    """Parse the credentials from the headers based on the Bearer Auth scheme."""
    try:
        parts = auth_header.split()
        if len(parts) != 2 or parts[0].lower() != "bearer":
            raise ValueError("Invalid Authorization header format")
        token = parts[1]
        return "", token
    except ValueError as e:
        raise ValueError("Invalid bearer token") from e

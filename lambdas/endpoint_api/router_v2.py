"""Router v2 – API Gateway REST API (AWS_PROXY) integration.

This module replaces router.py (v1), which was designed for HTTP API (payload
format 2.0) using ``rawPath`` and ``requestContext.http.method``.  Router v2
targets the REST API proxy integration format instead, reading ``path`` and
``httpMethod`` from the event.  It also handles base64 body decoding and
stage-prefix stripping.

Authentication is enforced at the API Gateway level via API Keys + Usage Plans.
This Lambda assumes all requests have already been authorized by API Gateway.
"""

import base64
import json
import logging
import os

import bl_conversation_monitoring.main as bl_conversation_monitoring
import bl_message_monitoring.main as bl_message_monitoring
import bl_summaries.main as bl_summaries
import bl_texter_simulator.main as bl_texter_simulator
import bl_training_final_assessment.main as bl_training_final_assessment

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

BASE_URI_PREFIX = "api"

CORS_HEADERS = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
    "Access-Control-Allow-Headers": "*",
}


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

    # Strip the stage prefix (e.g., /dev) that API Gateway prepends
    stage = event.get("requestContext", {}).get("stage", "")
    if stage and path.startswith(f"/{stage}"):
        path = path[len(f"/{stage}") :]

    # Routing table — same handlers as router.py
    if path == f"/{BASE_URI_PREFIX}/v1/texter_simulator" and method == "POST":
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/texter_simulator")
        return _texter_simulator_handle_v1(event)
    if path.startswith(f"/{BASE_URI_PREFIX}/v2/texter_simulator") and method == "POST":
        logger.info(f"Calling /{BASE_URI_PREFIX}/v2/texter_simulator")
        return _with_cors(
            bl_texter_simulator.function_handler(
                event=event, workspace=workspace, aws_region=aws_region
            )
        )
    if (
        path.startswith(f"/{BASE_URI_PREFIX}/v1/summary/invocation")
        and method == "POST"
    ):
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/summary/invocation")
        return _with_cors(
            bl_summaries.function_handler(
                event=event, workspace=workspace, aws_region=aws_region
            )
        )
    if (
        path.startswith(f"/{BASE_URI_PREFIX}/v1/texter_simulator_training")
        and method == "POST"
    ):
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/texter_simulator_training")
        return _with_cors(
            bl_training_final_assessment.function_handler(
                event=event, workspace=workspace, aws_region=aws_region
            )
        )
    if (
        path.startswith(f"/{BASE_URI_PREFIX}/v1/message_monitoring")
        and method == "POST"
    ):
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/message_monitoring")
        return _with_cors(
            bl_message_monitoring.function_handler(
                event=event, workspace=workspace, aws_region=aws_region
            )
        )
    if (
        path.startswith(f"/{BASE_URI_PREFIX}/v1/conversation_monitoring")
        and method == "POST"
    ):
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/conversation_monitoring")
        return _with_cors(
            bl_conversation_monitoring.function_handler(
                event=event, workspace=workspace, aws_region=aws_region
            )
        )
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


def _texter_simulator_handle_v1(event):
    """Dummy response for the texter simulator v1 endpoint."""
    return _response(200, {"message": "Dummy response from v1/texter_simulator!"})

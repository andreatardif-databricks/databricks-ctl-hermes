"""Router v2 – API Gateway REST API (AWS_PROXY) entry point.

Extracts ``path`` and ``httpMethod`` from the event, handles base64 body
decoding and stage-prefix stripping, then delegates to :mod:`core_router`
for routing and dispatch.  Every response is wrapped with CORS headers.

Authentication is enforced at the API Gateway level via API Keys + Usage Plans.

Terraform handler: ``router_v2.main``  (preprod)
"""

import base64
import json
import logging
import os

import core_router

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

CORS_HEADERS = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
    "Access-Control-Allow-Headers": "*",
}


def main(event, context):
    """Entry point for API Gateway REST API proxy integration (AWS_PROXY)."""
    path = event.get("path", "")

    # Decode body if base64-encoded
    body = event.get("body", "")
    if event.get("isBase64Encoded") and body:
        body = base64.b64decode(body).decode("utf-8")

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

    # --- Body parsing ---
    if not body:
        return _response(400, {"message": "Request body is missing"})
    try:
        app_request = json.loads(body)
    except json.JSONDecodeError:
        return _response(400, {"message": "Invalid JSON in request body"})

    result = core_router.dispatch(
        path=path,
        app_request=app_request,
        workspace=workspace,
        aws_region=aws_region,
        ssm_style="v2",
    )
    return _with_cors(result)


# ---------------------------------------------------------------------------
# CORS helpers (v2-specific — v1 relies on Function URL config)
# ---------------------------------------------------------------------------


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

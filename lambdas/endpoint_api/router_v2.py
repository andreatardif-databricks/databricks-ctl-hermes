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
from common_utils.aws_config import get_endpoint_credentials

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

BASE_URI_PREFIX = "api"

CORS_HEADERS = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
    "Access-Control-Allow-Headers": "*",
}

# Full SSM parameter name templates for preprod (workspace is the only runtime variable).
_SSM_PARAMS = {
    "texter_simulator": {
        "endpoint_url": "/databricks/{workspace}/serving-endpoint/texter_simulator/endpoint_url",
        "bearer_token": "/databricks/{workspace}/serving-endpoint/texter_simulator/endpoint_bearer_token_arn",
    },
    "training_final_assessment": {
        "endpoint_url": "/databricks/{workspace}/serving-endpoint/texter_simulator/endpoint_url",
        "bearer_token": "/databricks/{workspace}/serving-endpoint/texter_simulator/endpoint_bearer_token_arn",
    },
    "summaries": {
        "endpoint_url": "/databricks/{workspace}/serving-endpoint/summary/endpoint_url",
        "bearer_token": "/databricks/{workspace}/serving-endpoint/summary/endpoint_bearer_token_arn",
    },
    "message_monitoring": {
        "endpoint_url": "/databricks/{workspace}/serving-endpoint/message_monitoring_llm/endpoint_url",
        "bearer_token": "/databricks/{workspace}/serving-endpoint/message_monitoring_llm/endpoint_bearer_token_arn",
    },
}


def main(event, context):
    """Entry point for API Gateway REST API proxy integration (AWS_PROXY)."""

    # API Gateway proxy event format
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

    # --- Body parsing (shared across all POST endpoints) ---
    if not body:
        return _response(400, {"message": "Request body is missing"})
    try:
        app_request = json.loads(body)
    except json.JSONDecodeError:
        return _response(400, {"message": "Invalid JSON in request body"})

    # --- Dispatch table ---
    dispatch = {
        f"/{BASE_URI_PREFIX}/v1/texter_simulator": lambda: (
            _texter_simulator_handle_v1()
        ),
        f"/{BASE_URI_PREFIX}/v2/texter_simulator": lambda: _dispatch_with_credentials(
            bl_texter_simulator.function_handler,
            app_request,
            workspace,
            aws_region,
            "texter_simulator",
        ),
        f"/{BASE_URI_PREFIX}/v1/summary/invocation": lambda: _dispatch_with_credentials(
            bl_summaries.function_handler,
            app_request,
            workspace,
            aws_region,
            "summaries",
        ),
        f"/{BASE_URI_PREFIX}/v1/texter_simulator_training": lambda: (
            _dispatch_with_credentials(
                bl_training_final_assessment.function_handler,
                app_request,
                workspace,
                aws_region,
                "training_final_assessment",
            )
        ),
        f"/{BASE_URI_PREFIX}/v1/message_monitoring": lambda: _dispatch_with_credentials(
            bl_message_monitoring.function_handler,
            app_request,
            workspace,
            aws_region,
            "message_monitoring",
        ),
        f"/{BASE_URI_PREFIX}/v1/conversation_monitoring": lambda: (
            bl_conversation_monitoring.function_handler(app_request=app_request)
        ),
    }

    handler = dispatch.get(path)
    if handler:
        logger.info(f"Dispatching to {path}")
        return _with_cors(handler())
    logger.warning(f"Unexpected path reached Lambda: {path}")
    return _response(404, {"message": f'Resource(endpoint: "{path}") Not Found'})


def _dispatch_with_credentials(handler, app_request, workspace, aws_region, module_key):
    """Retrieve LLM endpoint credentials and call the BL handler."""
    params = _SSM_PARAMS[module_key]
    endpoint_url_ssm_name = params["endpoint_url"].format(workspace=workspace)
    token_ssm_name = params["bearer_token"].format(workspace=workspace)
    endpoint_url, endpoint_bearer_token = get_endpoint_credentials(
        aws_region, endpoint_url_ssm_name, token_ssm_name
    )
    return handler(
        app_request=app_request,
        endpoint_url=endpoint_url,
        endpoint_bearer_token=endpoint_bearer_token,
    )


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


def _texter_simulator_handle_v1():
    """Dummy response for the texter simulator v1 endpoint."""
    return _response(200, {"message": "Dummy response from v1/texter_simulator!"})

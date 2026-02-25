import base64
import json
import logging
import os

import boto3

import bl_conversation_monitoring.main as bl_conversation_monitoring
import bl_message_monitoring.main as bl_message_monitoring
import bl_summaries.main as bl_summaries
import bl_texter_simulator.main as bl_texter_simulator
import bl_training_final_assessment.main as bl_training_final_assessment
from common_utils.aws_config import get_endpoint_credentials

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

BASE_URI_PREFIX = "api"

# Full SSM parameter name templates for dev/prod (workspace is the only runtime variable).
_SSM_PARAMS = {
    "texter_simulator": {
        "endpoint_url": "/{workspace}/api/v2/texter_simulator/endpoint_url",
        "bearer_token": "/{workspace}/api/v2/texter_simulator/endpoint_bearer_token_link",
    },
    "training_final_assessment": {
        "endpoint_url": "/{workspace}/api/v2/texter_simulator/endpoint_url",
        "bearer_token": "/{workspace}/api/v2/texter_simulator/endpoint_bearer_token_link",
    },
    "summaries": {
        "endpoint_url": "/{workspace}/api/v1/summary/endpoint_url",
        "bearer_token": "/{workspace}/api/v1/summary/endpoint_bearer_token_link",
    },
    "message_monitoring": {
        "endpoint_url": "/{workspace}/api/v1/message_monitoring/endpoint_url",
        "bearer_token": "/{workspace}/api/v1/message_monitoring/endpoint_bearer_token_link",
    },
}


def main(event, context):
    # Extract the path and method from the event object
    path = event.get("rawPath", "")
    method = event.get("requestContext", {}).get("http", {}).get("method", "")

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

    # --- Body parsing (shared across all POST endpoints) ---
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

    # Define the routing logic
    # new route(s) should be added here
    if path == (f"/{BASE_URI_PREFIX}/v1/texter_simulator") and method == "POST":
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/texter_simulator")
        return texter_simulator_handle_v1(event, session)
    if path.startswith(f"/{BASE_URI_PREFIX}/v2/texter_simulator") and method == "POST":
        logger.info(f"Calling /{BASE_URI_PREFIX}/v2/texter_simulator")
        return _dispatch_with_credentials(
            bl_texter_simulator.function_handler,
            app_request,
            workspace,
            aws_region,
            "texter_simulator",
        )
    if (
        path.startswith(f"/{BASE_URI_PREFIX}/v1/summary/invocation")
        and method == "POST"
    ):
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/summary/invocation")
        return _dispatch_with_credentials(
            bl_summaries.function_handler,
            app_request,
            workspace,
            aws_region,
            "summaries",
        )
    if (
        path.startswith(f"/{BASE_URI_PREFIX}/v1/texter_simulator_training")
        and method == "POST"
    ):
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/texter_simulator_training")
        return _dispatch_with_credentials(
            bl_training_final_assessment.function_handler,
            app_request,
            workspace,
            aws_region,
            "training_final_assessment",
        )
    if (
        path.startswith(f"/{BASE_URI_PREFIX}/v1/message_monitoring")
        and method == "POST"
    ):
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/message_monitoring")
        return _dispatch_with_credentials(
            bl_message_monitoring.function_handler,
            app_request,
            workspace,
            aws_region,
            "message_monitoring",
        )
    if (
        path.startswith(f"/{BASE_URI_PREFIX}/v1/conversation_monitoring")
        and method == "POST"
    ):
        logger.info(f"Calling /{BASE_URI_PREFIX}/v1/conversation_monitoring")
        return bl_conversation_monitoring.function_handler(app_request=app_request)
    logger.info(f"Called unknown endpoint: /{BASE_URI_PREFIX}/{path}")
    return {
        "statusCode": 404,
        "body": json.dumps({"message": f'Resource(endpoint: "{path}") Not Found'}),
    }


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


def texter_simulator_handle_v1(event, session):
    """
    Dummy response for the texter simulator lambda function version 1
    """
    return {
        "statusCode": 200,
        "body": json.dumps({"message": "Dummy response from v1/texter_simulator!"}),
    }


def is_authorized(headers, auth_secret_arn, session):
    """
    Check if the request is authorized based on api key token
    """
    try:
        username, provided_token = parse_auth_header(headers)
    except ValueError as e:
        logger.error(f"Error parsing credentials: {e}")
        return False
    # Retrieve the bearer token from Secrets Manager
    asm_client = session.client("secretsmanager")
    token = asm_client.get_secret_value(SecretId=auth_secret_arn)["SecretString"]
    if provided_token != token:
        logger.error("Bearer token mismatch")
        return False

    return True


def parse_auth_header(headers) -> tuple[str, str]:
    """
    Parse the credentials from the headers based on the Auth scheme
    """
    auth_header = headers.get("authorization", headers.get("Authorization", None))
    if not auth_header:
        raise ValueError("No authentication header")

    auth_type = auth_header.split(" ")[0].lower()
    if auth_header and auth_type == "basic":
        # Decode the Basic Auth header
        username, password = parse_basic_auth(auth_header)
        return username, password
    if auth_header and auth_type == "bearer":
        # Decode the Bearer token
        return parse_bearer_token(auth_header)
    raise ValueError("Authorization header missing or not Basic")


def parse_basic_auth(auth_header) -> tuple[str, str]:
    """
    Parse the credentials from the headers based on the Basic Auth scheme
    """
    try:
        auth_value = auth_header.split(" ")[1]
        decoded = base64.b64decode(auth_value).decode("utf-8")
        username, password = decoded.split(":")
        return username, password
    except (ValueError, TypeError, base64.binascii.Error) as e:
        raise ValueError("Invalid basic auth credentials") from e


def parse_bearer_token(auth_header) -> tuple[str, str]:
    """
    Parse the credentials from the headers based on the Bearer Auth scheme
    """
    try:
        parts = auth_header.split()
        if len(parts) != 2 or parts[0].lower() != "bearer":
            raise ValueError("Invalid Authorization header format")
        token = parts[1]
        return "", token
    except ValueError as e:
        raise ValueError("Invalid bearer token") from e

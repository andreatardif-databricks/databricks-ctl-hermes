"""Shared routing core for endpoint_api Lambda.

Both ``router.py`` (v1 / HTTP API) and ``router_v2.py`` (v2 / REST API) delegate
here after normalizing their event format and applying version-specific auth/CORS.

New routes should be added to ``ROUTES`` in this module — the entry-point wrappers
do not need to change.
"""

import json
import logging
import sys

import bl_conversation_monitoring.main as bl_conversation_monitoring  # noqa: F401
import bl_message_monitoring.main as bl_message_monitoring  # noqa: F401
import bl_summaries.main as bl_summaries  # noqa: F401
import bl_texter_simulator.main as bl_texter_simulator  # noqa: F401
import bl_training_final_assessment.main as bl_training_final_assessment  # noqa: F401
from common_utils.aws_config import get_endpoint_credentials

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

BASE_URI_PREFIX = "api"

# ---------------------------------------------------------------------------
# SSM parameter templates — keyed by (style, module_key)
# ---------------------------------------------------------------------------

_SSM_TEMPLATES = {
    "v1": {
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
    },
    "v2": {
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
    },
}


def get_ssm_params(workspace: str, ssm_style: str, module_key: str) -> dict:
    """Return resolved SSM parameter names for the given style and module."""
    templates = _SSM_TEMPLATES[ssm_style][module_key]
    return {k: v.format(workspace=workspace) for k, v in templates.items()}


# ---------------------------------------------------------------------------
# Route table
# ---------------------------------------------------------------------------

# Each entry maps path -> handler config.
#   - "module": module attribute name on this module (resolved at dispatch time
#               so that unittest.mock.patch works correctly)
#   - "module_key": key into _SSM_TEMPLATES (None = no credentials needed)
ROUTES = {
    f"/{BASE_URI_PREFIX}/v1/texter_simulator": {
        "module": None,  # uses dedicated texter_simulator_handle_v1
        "module_key": None,
    },
    f"/{BASE_URI_PREFIX}/v2/texter_simulator": {
        "module": "bl_texter_simulator",
        "module_key": "texter_simulator",
    },
    f"/{BASE_URI_PREFIX}/v1/summary/invocation": {
        "module": "bl_summaries",
        "module_key": "summaries",
    },
    f"/{BASE_URI_PREFIX}/v1/texter_simulator_training": {
        "module": "bl_training_final_assessment",
        "module_key": "training_final_assessment",
    },
    f"/{BASE_URI_PREFIX}/v1/message_monitoring": {
        "module": "bl_message_monitoring",
        "module_key": "message_monitoring",
    },
    f"/{BASE_URI_PREFIX}/v1/conversation_monitoring": {
        "module": "bl_conversation_monitoring",
        "module_key": None,
    },
}


def _get_handler(route: dict):
    """Resolve the function_handler from the module attribute name.

    Looking up at call time (rather than storing a direct reference) allows
    ``unittest.mock.patch.object`` on ``core_router.bl_*`` to take effect.
    """
    module_name = route["module"]
    this_module = sys.modules[__name__]
    return getattr(this_module, module_name).function_handler


# ---------------------------------------------------------------------------
# Dispatch
# ---------------------------------------------------------------------------


def dispatch(
    path: str, app_request: dict, workspace: str, aws_region: str, ssm_style: str
) -> dict:
    """Route a parsed request to the appropriate BL handler.

    Returns a response dict with statusCode, headers, body.
    """
    route = ROUTES.get(path)
    if not route:
        logger.warning(f"Unknown route: {path}")
        return {
            "statusCode": 404,
            "body": json.dumps({"message": f'Resource(endpoint: "{path}") Not Found'}),
        }

    logger.info(f"Dispatching to {path}")

    # Special-case: v1 texter simulator dummy endpoint
    if path == f"/{BASE_URI_PREFIX}/v1/texter_simulator":
        return texter_simulator_handle_v1()

    handler = _get_handler(route)

    # conversation_monitoring: no credentials needed
    if route["module_key"] is None:
        return handler(app_request=app_request)

    # Standard: fetch credentials, then call handler
    return _dispatch_with_credentials(
        handler,
        app_request,
        workspace,
        aws_region,
        route["module_key"],
        ssm_style,
    )


def _dispatch_with_credentials(
    handler, app_request, workspace, aws_region, module_key, ssm_style
):
    """Retrieve LLM endpoint credentials and call the BL handler."""
    params = get_ssm_params(workspace, ssm_style, module_key)
    endpoint_url, endpoint_bearer_token = get_endpoint_credentials(
        aws_region, params["endpoint_url"], params["bearer_token"]
    )
    return handler(
        app_request=app_request,
        endpoint_url=endpoint_url,
        endpoint_bearer_token=endpoint_bearer_token,
    )


def texter_simulator_handle_v1() -> dict:
    """Dummy response for the texter simulator v1 endpoint."""
    return {
        "statusCode": 200,
        "body": json.dumps({"message": "Dummy response from v1/texter_simulator!"}),
    }

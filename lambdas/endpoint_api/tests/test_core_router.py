"""Tests for core_router.py — route table, SSM params, dispatch logic."""

import json
from unittest.mock import MagicMock, patch

import pytest

import core_router

# ---------------------------------------------------------------------------
# Route table completeness
# ---------------------------------------------------------------------------

EXPECTED_PATHS = [
    "/api/v1/texter_simulator",
    "/api/v2/texter_simulator",
    "/api/v1/summary/invocation",
    "/api/v1/texter_simulator_training",
    "/api/v1/message_monitoring",
    "/api/v1/conversation_monitoring",
]


def test_route_table_contains_all_expected_paths():
    for path in EXPECTED_PATHS:
        assert path in core_router.ROUTES, f"Missing route: {path}"


def test_route_table_has_no_unexpected_paths():
    assert set(core_router.ROUTES.keys()) == set(EXPECTED_PATHS)


# ---------------------------------------------------------------------------
# SSM param resolution
# ---------------------------------------------------------------------------


class TestGetSsmParams:
    def test_v1_texter_simulator(self):
        params = core_router.get_ssm_params("ctl-dev", "v1", "texter_simulator")
        assert params["endpoint_url"] == "/ctl-dev/api/v2/texter_simulator/endpoint_url"
        assert (
            params["bearer_token"]
            == "/ctl-dev/api/v2/texter_simulator/endpoint_bearer_token_link"
        )

    def test_v2_texter_simulator(self):
        params = core_router.get_ssm_params("ctl-preprod", "v2", "texter_simulator")
        assert (
            params["endpoint_url"]
            == "/databricks/ctl-preprod/serving-endpoint/texter_simulator/endpoint_url"
        )
        assert (
            params["bearer_token"]
            == "/databricks/ctl-preprod/serving-endpoint/texter_simulator/endpoint_bearer_token_arn"
        )

    def test_v1_summaries(self):
        params = core_router.get_ssm_params("ctl-prod", "v1", "summaries")
        assert params["endpoint_url"] == "/ctl-prod/api/v1/summary/endpoint_url"

    def test_v2_message_monitoring(self):
        params = core_router.get_ssm_params("ctl-preprod", "v2", "message_monitoring")
        assert (
            params["endpoint_url"]
            == "/databricks/ctl-preprod/serving-endpoint/message_monitoring_llm/endpoint_url"
        )

    def test_invalid_style_raises_key_error(self):
        with pytest.raises(KeyError):
            core_router.get_ssm_params("ws", "v99", "texter_simulator")

    def test_invalid_module_key_raises_key_error(self):
        with pytest.raises(KeyError):
            core_router.get_ssm_params("ws", "v1", "nonexistent")


# ---------------------------------------------------------------------------
# Dispatch
# ---------------------------------------------------------------------------


def test_unknown_route_returns_404():
    result = core_router.dispatch(
        path="/api/v99/nope",
        app_request={"ok": True},
        workspace="ctl-dev",
        aws_region="us-east-1",
        ssm_style="v1",
    )
    assert result["statusCode"] == 404
    assert "nope" in json.loads(result["body"])["message"]


def test_v1_texter_simulator_returns_dummy_response():
    result = core_router.dispatch(
        path="/api/v1/texter_simulator",
        app_request={"ok": True},
        workspace="ctl-dev",
        aws_region="us-east-1",
        ssm_style="v1",
    )
    assert result["statusCode"] == 200
    body = json.loads(result["body"])
    assert "dummy" in body["message"].lower()


def test_conversation_monitoring_dispatches_without_credentials():
    canned = {"statusCode": 200, "body": json.dumps({"ok": True})}
    with patch.object(
        core_router,
        "bl_conversation_monitoring",
        MagicMock(function_handler=MagicMock(return_value=canned)),
    ):
        result = core_router.dispatch(
            path="/api/v1/conversation_monitoring",
            app_request={"test": True},
            workspace="ctl-dev",
            aws_region="us-east-1",
            ssm_style="v1",
        )
    assert result["statusCode"] == 200


@pytest.mark.parametrize(
    "path,module_attr",
    [
        ("/api/v2/texter_simulator", "bl_texter_simulator"),
        ("/api/v1/summary/invocation", "bl_summaries"),
        ("/api/v1/texter_simulator_training", "bl_training_final_assessment"),
        ("/api/v1/message_monitoring", "bl_message_monitoring"),
    ],
)
def test_credential_routes_dispatch_with_credentials(path, module_attr):
    """Routes that need credentials call get_endpoint_credentials and pass them through."""
    canned = {"statusCode": 200, "body": json.dumps({"ok": True})}

    mock_handler = MagicMock(return_value=canned)

    with (
        patch.object(
            core_router,
            module_attr,
            MagicMock(function_handler=mock_handler),
        ),
        patch(
            "core_router.get_endpoint_credentials",
            return_value=("https://mock-endpoint", "fake-token"),
        ),
    ):
        result = core_router.dispatch(
            path=path,
            app_request={"test": True},
            workspace="ctl-dev",
            aws_region="us-east-1",
            ssm_style="v2",
        )
    assert result["statusCode"] == 200
    mock_handler.assert_called_once_with(
        app_request={"test": True},
        endpoint_url="https://mock-endpoint",
        endpoint_bearer_token="fake-token",
    )


def test_texter_simulator_handle_v1_returns_dummy():
    result = core_router.texter_simulator_handle_v1()
    assert result["statusCode"] == 200
    assert "dummy" in json.loads(result["body"])["message"].lower()

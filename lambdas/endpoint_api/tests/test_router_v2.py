"""Tests for router_v2.py — routing, input edge cases, output formatting."""

import json
from unittest.mock import MagicMock, patch

import pytest

import core_router
import router_v2

# ---------------------------------------------------------------------------
# Routing dispatch
# ---------------------------------------------------------------------------

VALID_ROUTES = [
    "/api/v1/texter_simulator",
    "/api/v2/texter_simulator",
    "/api/v1/summary/invocation",
    "/api/v1/texter_simulator_training",
    "/api/v1/message_monitoring",
    "/api/v1/conversation_monitoring",
]


@pytest.mark.parametrize("path", VALID_ROUTES)
def test_each_registered_route_dispatches_to_its_handler_and_returns_200(
    path, make_apigw_event, monkeypatch
):
    """Each known path dispatches to a handler and returns 200 (handlers mocked)."""
    monkeypatch.setenv("WORKSPACE", "ctl-dev")

    canned = {"statusCode": 200, "body": json.dumps({"ok": True})}

    with (
        patch.object(
            core_router,
            "bl_texter_simulator",
            MagicMock(function_handler=MagicMock(return_value=canned)),
        ),
        patch.object(
            core_router,
            "bl_summaries",
            MagicMock(function_handler=MagicMock(return_value=canned)),
        ),
        patch.object(
            core_router,
            "bl_training_final_assessment",
            MagicMock(function_handler=MagicMock(return_value=canned)),
        ),
        patch.object(
            core_router,
            "bl_message_monitoring",
            MagicMock(function_handler=MagicMock(return_value=canned)),
        ),
        patch.object(
            core_router,
            "bl_conversation_monitoring",
            MagicMock(function_handler=MagicMock(return_value=canned)),
        ),
        patch(
            "core_router.get_endpoint_credentials",
            return_value=("https://mock-endpoint", "fake-token"),
        ),
    ):
        event = make_apigw_event(path=path, body='{"test": true}')
        result = router_v2.main(event, None)
        assert result["statusCode"] == 200


# ---------------------------------------------------------------------------
# Input edge cases
# ---------------------------------------------------------------------------


def test_request_to_unregistered_path_returns_404_with_path_in_error_message(
    make_apigw_event, monkeypatch
):
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(path="/api/v1/nonexistent", body='{"ok": true}')
    result = router_v2.main(event, None)
    assert result["statusCode"] == 404
    assert "nonexistent" in json.loads(result["body"])["message"]


def test_request_with_empty_path_and_no_stage_returns_404(
    make_apigw_event, monkeypatch
):
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(path="", body='{"ok": true}', stage="")
    result = router_v2.main(event, None)
    assert result["statusCode"] == 404


def test_unset_workspace_env_var_falls_back_to_default_ctl_dev_and_succeeds(
    make_apigw_event, monkeypatch
):
    """When WORKSPACE env var is unset, router falls back to 'ctl-dev' default."""
    monkeypatch.delenv("WORKSPACE", raising=False)
    event = make_apigw_event(path="/api/v1/texter_simulator", body='{"ok": true}')
    result = router_v2.main(event, None)
    # Default "ctl-dev" is used — request proceeds normally (dummy v1 endpoint)
    assert result["statusCode"] == 200


def test_api_gateway_stage_prefix_is_stripped_before_route_matching(
    make_apigw_event, monkeypatch
):
    """Path '/dev/api/v1/texter_simulator' is stripped to '/api/v1/texter_simulator'."""
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(
        path="/api/v1/texter_simulator", body='{"ok": true}', stage="dev"
    )

    result = router_v2.main(event, None)
    assert result["statusCode"] == 200


def test_base64_encoded_body_is_decoded_and_parsed_before_dispatching_to_handler(
    make_apigw_event, monkeypatch
):
    """Base64-encoded body is decoded and parsed before dispatching to handler."""
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    original_body = '{"key": "value"}'

    captured_requests = []

    def capture_handler(*, app_request, endpoint_url, endpoint_bearer_token):
        captured_requests.append(app_request)
        return {"statusCode": 200, "body": "{}"}

    event = make_apigw_event(
        path="/api/v2/texter_simulator",
        body=original_body,
        base64_encode=True,
    )

    with (
        patch.object(
            core_router,
            "bl_texter_simulator",
            MagicMock(function_handler=capture_handler),
        ),
        patch(
            "core_router.get_endpoint_credentials",
            return_value=("https://mock-endpoint", "fake-token"),
        ),
    ):
        router_v2.main(event, None)

    assert captured_requests[0] == {"key": "value"}


def test_non_base64_body_is_parsed_and_forwarded_to_handler(
    make_apigw_event, monkeypatch
):
    """Non-base64 body is parsed and forwarded as dict."""
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    original_body = '{"key": "value"}'

    captured_requests = []

    def capture_handler(*, app_request, endpoint_url, endpoint_bearer_token):
        captured_requests.append(app_request)
        return {"statusCode": 200, "body": "{}"}

    event = make_apigw_event(
        path="/api/v2/texter_simulator",
        body=original_body,
        base64_encode=False,
    )

    with (
        patch.object(
            core_router,
            "bl_texter_simulator",
            MagicMock(function_handler=capture_handler),
        ),
        patch(
            "core_router.get_endpoint_credentials",
            return_value=("https://mock-endpoint", "fake-token"),
        ),
    ):
        router_v2.main(event, None)

    assert captured_requests[0] == {"key": "value"}


# ---------------------------------------------------------------------------
# Body validation (moved from BL modules to router)
# ---------------------------------------------------------------------------


def test_missing_body_returns_400_with_missing_message(make_apigw_event, monkeypatch):
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(path="/api/v2/texter_simulator", body=None, stage="dev")
    # Ensure body is empty/missing
    event["body"] = ""
    event["isBase64Encoded"] = False
    result = router_v2.main(event, None)
    assert result["statusCode"] == 400
    assert "missing" in json.loads(result["body"])["message"].lower()


def test_malformed_json_body_returns_400_with_invalid_message(
    make_apigw_event, monkeypatch
):
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(
        path="/api/v2/texter_simulator", body="{{not json", stage="dev"
    )
    # Override to prevent base64 issues
    event["body"] = "{{not json"
    event["isBase64Encoded"] = False
    result = router_v2.main(event, None)
    assert result["statusCode"] == 400
    assert "invalid" in json.loads(result["body"])["message"].lower()


# ---------------------------------------------------------------------------
# Output edge cases
# ---------------------------------------------------------------------------


def test_successful_response_includes_all_cors_headers(make_apigw_event, monkeypatch):
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(path="/api/v1/texter_simulator", body='{"ok": true}')
    result = router_v2.main(event, None)
    assert result["headers"]["Access-Control-Allow-Origin"] == "*"
    assert "POST" in result["headers"]["Access-Control-Allow-Methods"]


def test_404_response_includes_cors_headers(make_apigw_event, monkeypatch):
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(path="/api/v99/nope", body='{"ok": true}')
    result = router_v2.main(event, None)
    assert result["statusCode"] == 404
    assert result["headers"]["Access-Control-Allow-Origin"] == "*"


def test_downstream_handler_error_response_still_includes_cors_headers(
    make_apigw_event, monkeypatch
):
    """CORS headers present even when a downstream handler returns an error."""
    monkeypatch.setenv("WORKSPACE", "ctl-dev")

    def exploding_handler(*, app_request, endpoint_url, endpoint_bearer_token):
        return {"statusCode": 500, "body": json.dumps({"error": "boom"})}

    with (
        patch.object(
            core_router,
            "bl_texter_simulator",
            MagicMock(function_handler=exploding_handler),
        ),
        patch(
            "core_router.get_endpoint_credentials",
            return_value=("https://mock-endpoint", "fake-token"),
        ),
    ):
        event = make_apigw_event(path="/api/v2/texter_simulator", body='{"ok": true}')
        result = router_v2.main(event, None)

    assert result["headers"]["Access-Control-Allow-Origin"] == "*"


def test_v1_texter_simulator_returns_dummy_response_with_message_key(
    make_apigw_event, monkeypatch
):
    """/api/v1/texter_simulator returns the dummy response."""
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(path="/api/v1/texter_simulator", body='{"ok": true}')
    result = router_v2.main(event, None)
    assert result["statusCode"] == 200
    body = json.loads(result["body"])
    assert "message" in body
    assert "dummy" in body["message"].lower()

"""Tests for router_v2.py — routing, input edge cases, output formatting."""

import json
from unittest.mock import MagicMock, patch

import pytest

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
            router_v2,
            "bl_texter_simulator",
            MagicMock(function_handler=MagicMock(return_value=canned)),
        ),
        patch.object(
            router_v2,
            "bl_summaries",
            MagicMock(function_handler=MagicMock(return_value=canned)),
        ),
        patch.object(
            router_v2,
            "bl_training_final_assessment",
            MagicMock(function_handler=MagicMock(return_value=canned)),
        ),
        patch.object(
            router_v2,
            "bl_message_monitoring",
            MagicMock(function_handler=MagicMock(return_value=canned)),
        ),
        patch.object(
            router_v2,
            "bl_conversation_monitoring",
            MagicMock(function_handler=MagicMock(return_value=canned)),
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
    event = make_apigw_event(path="/api/v1/nonexistent", body="{}")
    result = router_v2.main(event, None)
    assert result["statusCode"] == 404
    assert "nonexistent" in json.loads(result["body"])["message"]


def test_request_with_empty_path_and_no_stage_returns_404(
    make_apigw_event, monkeypatch
):
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(path="", body="{}", stage="")
    result = router_v2.main(event, None)
    assert result["statusCode"] == 404


def test_unset_workspace_env_var_falls_back_to_default_ctl_dev_and_succeeds(
    make_apigw_event, monkeypatch
):
    """When WORKSPACE env var is unset, router falls back to 'ctl-dev' default."""
    monkeypatch.delenv("WORKSPACE", raising=False)
    event = make_apigw_event(path="/api/v1/texter_simulator", body="{}")
    result = router_v2.main(event, None)
    # Default "ctl-dev" is used — request proceeds normally (dummy v1 endpoint)
    assert result["statusCode"] == 200


def test_api_gateway_stage_prefix_is_stripped_before_route_matching(
    make_apigw_event, monkeypatch
):
    """Path '/dev/api/v1/texter_simulator' is stripped to '/api/v1/texter_simulator'."""
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(path="/api/v1/texter_simulator", body="{}", stage="dev")

    with patch.object(
        router_v2,
        "bl_texter_simulator",
        MagicMock(
            function_handler=MagicMock(return_value={"statusCode": 200, "body": "{}"})
        ),
    ):
        result = router_v2.main(event, None)
        assert result["statusCode"] == 200


def test_base64_encoded_body_is_decoded_before_dispatching_to_handler(
    make_apigw_event, monkeypatch
):
    """Base64-encoded body is decoded before dispatching to handler."""
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    original_body = '{"key": "value"}'

    captured_events = []

    def capture_handler(*, event, workspace, aws_region):
        captured_events.append(event)
        return {"statusCode": 200, "body": "{}"}

    event = make_apigw_event(
        path="/api/v2/texter_simulator",
        body=original_body,
        base64_encode=True,
    )

    with patch.object(
        router_v2,
        "bl_texter_simulator",
        MagicMock(function_handler=capture_handler),
    ):
        router_v2.main(event, None)

    assert captured_events[0]["body"] == original_body


def test_non_base64_body_is_forwarded_unchanged_to_handler(
    make_apigw_event, monkeypatch
):
    """Non-base64 body is forwarded unchanged."""
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    original_body = '{"key": "value"}'

    captured_events = []

    def capture_handler(*, event, workspace, aws_region):
        captured_events.append(event)
        return {"statusCode": 200, "body": "{}"}

    event = make_apigw_event(
        path="/api/v2/texter_simulator",
        body=original_body,
        base64_encode=False,
    )

    with patch.object(
        router_v2,
        "bl_texter_simulator",
        MagicMock(function_handler=capture_handler),
    ):
        router_v2.main(event, None)

    assert captured_events[0]["body"] == original_body


# ---------------------------------------------------------------------------
# Output edge cases
# ---------------------------------------------------------------------------


def test_successful_response_includes_all_cors_headers(make_apigw_event, monkeypatch):
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(path="/api/v1/texter_simulator", body="{}")
    result = router_v2.main(event, None)
    assert result["headers"]["Access-Control-Allow-Origin"] == "*"
    assert "POST" in result["headers"]["Access-Control-Allow-Methods"]


def test_404_response_includes_cors_headers(make_apigw_event, monkeypatch):
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(path="/api/v99/nope", body="{}")
    result = router_v2.main(event, None)
    assert result["statusCode"] == 404
    assert result["headers"]["Access-Control-Allow-Origin"] == "*"


def test_downstream_handler_error_response_still_includes_cors_headers(
    make_apigw_event, monkeypatch
):
    """CORS headers present even when a downstream handler returns an error."""
    monkeypatch.setenv("WORKSPACE", "ctl-dev")

    def exploding_handler(*, event, workspace, aws_region):
        return {"statusCode": 500, "body": json.dumps({"error": "boom"})}

    with patch.object(
        router_v2,
        "bl_texter_simulator",
        MagicMock(function_handler=exploding_handler),
    ):
        event = make_apigw_event(path="/api/v2/texter_simulator", body="{}")
        result = router_v2.main(event, None)

    assert result["headers"]["Access-Control-Allow-Origin"] == "*"


def test_v1_texter_simulator_returns_dummy_response_with_message_key(
    make_apigw_event, monkeypatch
):
    """/api/v1/texter_simulator returns the dummy response."""
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    event = make_apigw_event(path="/api/v1/texter_simulator", body="{}")
    result = router_v2.main(event, None)
    assert result["statusCode"] == 200
    body = json.loads(result["body"])
    assert "message" in body
    assert "dummy" in body["message"].lower()

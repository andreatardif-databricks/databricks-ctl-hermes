"""Tests for bl_message_monitoring — output shape."""

import json
from unittest.mock import patch

import bl_message_monitoring.main as bl_mm_main

# ---------------------------------------------------------------------------
# Output edge cases
# ---------------------------------------------------------------------------


def test_successful_request_returns_200_with_predictions_list_containing_dict_with_key_0():
    """Response is {"predictions": [{"0": {...}}]}."""
    app_request = {
        "inputs": {
            "conversation_id": "conv-1",
            "message_id": "msg-1",
            "previous_messages": "User: I feel sad\nHelper: Tell me more",
            "current_message": "I want to give up",
            "language": "en",
        }
    }
    fake_response = {
        "predictions": [
            {"0": {"message_id": "msg-1", "metadata": {"tags": ["IRA_Thoughts"]}}}
        ]
    }

    with patch(
        "bl_message_monitoring.main.process_app_request", return_value=fake_response
    ):
        result = bl_mm_main.function_handler(
            app_request=app_request,
            endpoint_url="https://mock-endpoint",
            endpoint_bearer_token="fake-token",  # noqa: S106
        )

    assert result["statusCode"] == 200
    body = json.loads(result["body"])
    assert "predictions" in body
    assert isinstance(body["predictions"], list)
    assert "0" in body["predictions"][0]


def test_unhandled_exception_in_business_logic_is_caught_and_returns_500_with_error_key():
    app_request = {"inputs": {"current_message": "test"}}

    with patch(
        "bl_message_monitoring.main.process_app_request",
        side_effect=RuntimeError("tokenizer crash"),
    ):
        result = bl_mm_main.function_handler(
            app_request=app_request,
            endpoint_url="https://mock-endpoint",
            endpoint_bearer_token="fake-token",  # noqa: S106
        )

    assert result["statusCode"] == 500
    body = json.loads(result["body"])
    assert "error" in body


def test_request_body_without_inputs_key_still_reaches_handler_using_defaults():
    """Body with no 'inputs' key should still reach process_app_request (defaults used)."""
    app_request = {"some_other_key": "value"}
    fake_response = {"predictions": [{"0": {}}]}

    with patch(
        "bl_message_monitoring.main.process_app_request", return_value=fake_response
    ):
        result = bl_mm_main.function_handler(
            app_request=app_request,
            endpoint_url="https://mock-endpoint",
            endpoint_bearer_token="fake-token",  # noqa: S106
        )

    assert result["statusCode"] == 200

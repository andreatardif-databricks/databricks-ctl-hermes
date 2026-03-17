"""Tests for bl_training_final_assessment — output shape."""

import json
from unittest.mock import patch

import bl_training_final_assessment.main as bl_tfa_main

# ---------------------------------------------------------------------------
# Output edge cases
# ---------------------------------------------------------------------------


def test_successful_request_returns_200_with_list_containing_dict_with_key_0():
    app_request = {
        "conversation_id": "conv-fa-1",
        "messages": [{"role": "user", "content": "hello"}],
        "language": "en",
        "scenario": "fa_parents_en",
    }
    fake_response = [{"0": "I understand."}]

    with patch(
        "bl_training_final_assessment.main.process_app_request",
        return_value=fake_response,
    ):
        result = bl_tfa_main.function_handler(
            app_request=app_request,
            endpoint_url="https://mock-endpoint",
            endpoint_bearer_token="fake-token",  # noqa: S106
        )

    assert result["statusCode"] == 200
    body = json.loads(result["body"])
    assert isinstance(body, list)
    assert "0" in body[0]


def test_unhandled_exception_in_business_logic_is_caught_and_returns_500_with_error_key():
    app_request = {"messages": [{"role": "user", "content": "hi"}]}

    with patch(
        "bl_training_final_assessment.main.process_app_request",
        side_effect=ValueError("invalid scenario"),
    ):
        result = bl_tfa_main.function_handler(
            app_request=app_request,
            endpoint_url="https://mock-endpoint",
            endpoint_bearer_token="fake-token",  # noqa: S106
        )

    assert result["statusCode"] == 500
    body = json.loads(result["body"])
    assert "error" in body

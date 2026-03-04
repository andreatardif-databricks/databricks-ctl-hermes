"""Tests for bl_summaries — output shape."""

import json
from unittest.mock import patch

import bl_summaries.main as bl_sum_main

# ---------------------------------------------------------------------------
# Output edge cases
# ---------------------------------------------------------------------------


def test_successful_request_returns_200_with_list_containing_dict_with_key_0():
    app_request = {
        "messages": [{"role": "user", "content": "conversation text"}],
        "summary_type": "transfer_basic",
        "language": "en",
    }
    fake_response = [{"0": "Summary of conversation."}]

    with patch("bl_summaries.main.process_app_request", return_value=fake_response):
        result = bl_sum_main.function_handler(
            app_request=app_request,
            endpoint_url="https://mock-endpoint",
            endpoint_bearer_token="fake-token",  # noqa: S106
        )

    assert result["statusCode"] == 200
    body = json.loads(result["body"])
    assert isinstance(body, list)
    assert "0" in body[0]


def test_unhandled_exception_in_business_logic_is_caught_and_returns_500_with_error_key():
    app_request = {"messages": []}

    with patch(
        "bl_summaries.main.process_app_request",
        side_effect=RuntimeError("model error"),
    ):
        result = bl_sum_main.function_handler(
            app_request=app_request,
            endpoint_url="https://mock-endpoint",
            endpoint_bearer_token="fake-token",  # noqa: S106
        )

    assert result["statusCode"] == 500
    body = json.loads(result["body"])
    assert "error" in body

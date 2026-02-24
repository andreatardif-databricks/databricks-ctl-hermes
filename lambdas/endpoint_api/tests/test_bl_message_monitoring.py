"""Tests for bl_message_monitoring — input validation & output shape."""

import json
from unittest.mock import patch

import boto3
from moto import mock_aws

import bl_message_monitoring.main as bl_mm_main

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


def _seed_aws(region="us-east-1", workspace="ctl-dev"):
    ssm = boto3.client("ssm", region_name=region)
    ssm.put_parameter(
        Name=f"/{workspace}/api/v1/message_monitoring/endpoint_url",
        Value="https://mock-endpoint.example.com/invocations",
        Type="String",
    )
    ssm.put_parameter(
        Name=f"/{workspace}/api/v1/message_monitoring/endpoint_bearer_token_link",
        Value="arn:aws:secretsmanager:us-east-1:123456789:secret:mock-token",
        Type="String",
    )
    sm = boto3.client("secretsmanager", region_name=region)
    sm.create_secret(
        Name="arn:aws:secretsmanager:us-east-1:123456789:secret:mock-token",
        SecretString="fake-bearer-token",
    )


def _make_event(body):
    return {"body": body if isinstance(body, str) else json.dumps(body)}


# ---------------------------------------------------------------------------
# Input edge cases
# ---------------------------------------------------------------------------


@mock_aws
def test_event_without_body_key_returns_400_with_missing_message(mock_aws_env):
    _seed_aws()
    result = bl_mm_main.function_handler(
        event={}, workspace="ctl-dev", aws_region="us-east-1"
    )
    assert result["statusCode"] == 400
    assert "missing" in result["body"].lower()


@mock_aws
def test_malformed_json_string_in_body_returns_400_with_invalid_message(mock_aws_env):
    _seed_aws()
    event = _make_event("{{bad")
    result = bl_mm_main.function_handler(
        event=event, workspace="ctl-dev", aws_region="us-east-1"
    )
    assert result["statusCode"] == 400
    assert "invalid" in result["body"].lower()


@mock_aws
def test_empty_string_body_returns_400_because_it_cannot_be_parsed_as_json(
    mock_aws_env,
):
    _seed_aws()
    event = _make_event("")
    result = bl_mm_main.function_handler(
        event=event, workspace="ctl-dev", aws_region="us-east-1"
    )
    assert result["statusCode"] == 400


# ---------------------------------------------------------------------------
# Output edge cases
# ---------------------------------------------------------------------------


@mock_aws
def test_successful_request_returns_200_with_predictions_list_containing_dict_with_key_0(
    mock_aws_env,
):
    """Response is {"predictions": [{"0": {...}}]}."""
    _seed_aws()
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
        event = _make_event(app_request)
        result = bl_mm_main.function_handler(
            event=event, workspace="ctl-dev", aws_region="us-east-1"
        )

    assert result["statusCode"] == 200
    body = json.loads(result["body"])
    assert "predictions" in body
    assert isinstance(body["predictions"], list)
    assert "0" in body["predictions"][0]


@mock_aws
def test_unhandled_exception_in_business_logic_is_caught_and_returns_500_with_error_key(
    mock_aws_env,
):
    _seed_aws()
    app_request = {"inputs": {"current_message": "test"}}

    with patch(
        "bl_message_monitoring.main.process_app_request",
        side_effect=RuntimeError("tokenizer crash"),
    ):
        event = _make_event(app_request)
        result = bl_mm_main.function_handler(
            event=event, workspace="ctl-dev", aws_region="us-east-1"
        )

    assert result["statusCode"] == 500
    body = json.loads(result["body"])
    assert "error" in body


@mock_aws
def test_request_body_without_inputs_key_still_reaches_handler_using_defaults(
    mock_aws_env,
):
    """Body with no 'inputs' key should still reach process_app_request (defaults used)."""
    _seed_aws()
    app_request = {"some_other_key": "value"}
    fake_response = {"predictions": [{"0": {}}]}

    with patch(
        "bl_message_monitoring.main.process_app_request", return_value=fake_response
    ):
        event = _make_event(app_request)
        result = bl_mm_main.function_handler(
            event=event, workspace="ctl-dev", aws_region="us-east-1"
        )

    assert result["statusCode"] == 200

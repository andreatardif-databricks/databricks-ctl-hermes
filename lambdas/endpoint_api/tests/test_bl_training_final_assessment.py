"""Tests for bl_training_final_assessment — input validation & output shape."""

import json
from unittest.mock import patch

import boto3
from moto import mock_aws

import bl_training_final_assessment.main as bl_tfa_main

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


def _seed_aws(region="us-east-1", workspace="ctl-dev"):
    ssm = boto3.client("ssm", region_name=region)
    ssm.put_parameter(
        Name=f"/{workspace}/api/v2/texter_simulator/endpoint_url",
        Value="https://mock-endpoint.example.com/invocations",
        Type="String",
    )
    ssm.put_parameter(
        Name=f"/{workspace}/api/v2/texter_simulator/endpoint_bearer_token_link",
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
    result = bl_tfa_main.function_handler(
        event={}, workspace="ctl-dev", aws_region="us-east-1"
    )
    assert result["statusCode"] == 400
    assert "missing" in result["body"].lower()


@mock_aws
def test_malformed_json_string_in_body_returns_400_with_invalid_message(mock_aws_env):
    _seed_aws()
    event = _make_event("{broken json")
    result = bl_tfa_main.function_handler(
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
    result = bl_tfa_main.function_handler(
        event=event, workspace="ctl-dev", aws_region="us-east-1"
    )
    assert result["statusCode"] == 400


# ---------------------------------------------------------------------------
# Output edge cases
# ---------------------------------------------------------------------------


@mock_aws
def test_successful_request_returns_200_with_list_containing_dict_with_key_0(
    mock_aws_env,
):
    _seed_aws()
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
        event = _make_event(app_request)
        result = bl_tfa_main.function_handler(
            event=event, workspace="ctl-dev", aws_region="us-east-1"
        )

    assert result["statusCode"] == 200
    body = json.loads(result["body"])
    assert isinstance(body, list)
    assert "0" in body[0]


@mock_aws
def test_unhandled_exception_in_business_logic_is_caught_and_returns_500_with_error_key(
    mock_aws_env,
):
    _seed_aws()
    app_request = {"messages": [{"role": "user", "content": "hi"}]}

    with patch(
        "bl_training_final_assessment.main.process_app_request",
        side_effect=ValueError("invalid scenario"),
    ):
        event = _make_event(app_request)
        result = bl_tfa_main.function_handler(
            event=event, workspace="ctl-dev", aws_region="us-east-1"
        )

    assert result["statusCode"] == 500
    body = json.loads(result["body"])
    assert "error" in body

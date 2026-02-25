"""Tests for common_utils.aws_config — shared credential retrieval."""

import boto3
from moto import mock_aws

from common_utils.aws_config import get_endpoint_credentials


def _seed_aws(
    region="us-east-1",
    endpoint_url_ssm_name="/ctl-dev/api/v1/test/endpoint_url",
    token_ssm_name="/ctl-dev/api/v1/test/endpoint_bearer_token_link",  # noqa: S107
):
    ssm = boto3.client("ssm", region_name=region)
    ssm.put_parameter(
        Name=endpoint_url_ssm_name,
        Value="https://mock-endpoint.example.com/invocations",
        Type="String",
    )
    ssm.put_parameter(
        Name=token_ssm_name,
        Value="arn:aws:secretsmanager:us-east-1:123456789:secret:mock-token",
        Type="String",
    )
    sm = boto3.client("secretsmanager", region_name=region)
    sm.create_secret(
        Name="arn:aws:secretsmanager:us-east-1:123456789:secret:mock-token",
        SecretString="fake-bearer-token",
    )


@mock_aws
def test_get_endpoint_credentials_returns_url_and_token(mock_aws_env):
    _seed_aws()
    url, token = get_endpoint_credentials(
        "us-east-1",
        "/ctl-dev/api/v1/test/endpoint_url",
        "/ctl-dev/api/v1/test/endpoint_bearer_token_link",
    )
    assert url == "https://mock-endpoint.example.com/invocations"
    assert token == "fake-bearer-token"  # noqa: S105


@mock_aws
def test_get_endpoint_credentials_uses_correct_ssm_params(mock_aws_env):
    _seed_aws(
        endpoint_url_ssm_name="/ctl-dev/api/v2/texter_simulator/endpoint_url",
        token_ssm_name="/ctl-dev/api/v2/texter_simulator/endpoint_bearer_token_link",  # noqa: S106
    )
    url, token = get_endpoint_credentials(
        "us-east-1",
        "/ctl-dev/api/v2/texter_simulator/endpoint_url",
        "/ctl-dev/api/v2/texter_simulator/endpoint_bearer_token_link",
    )
    assert url == "https://mock-endpoint.example.com/invocations"
    assert token == "fake-bearer-token"  # noqa: S105


@mock_aws
def test_get_endpoint_credentials_uses_correct_workspace(mock_aws_env):
    _seed_aws(
        endpoint_url_ssm_name="/ctl-prod/api/v1/summary/endpoint_url",
        token_ssm_name="/ctl-prod/api/v1/summary/endpoint_bearer_token_link",  # noqa: S106
    )
    url, token = get_endpoint_credentials(
        "us-east-1",
        "/ctl-prod/api/v1/summary/endpoint_url",
        "/ctl-prod/api/v1/summary/endpoint_bearer_token_link",
    )
    assert url == "https://mock-endpoint.example.com/invocations"
    assert token == "fake-bearer-token"  # noqa: S105

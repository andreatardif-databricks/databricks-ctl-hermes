"""Tests for common_utils.aws_config — shared credential retrieval."""

import boto3
from moto import mock_aws

from common_utils.aws_config import get_endpoint_credentials


def _seed_aws(region="us-east-1", workspace="ctl-dev", ssm_prefix="api/v1/test"):
    ssm = boto3.client("ssm", region_name=region)
    ssm.put_parameter(
        Name=f"/{workspace}/{ssm_prefix}/endpoint_url",
        Value="https://mock-endpoint.example.com/invocations",
        Type="String",
    )
    ssm.put_parameter(
        Name=f"/{workspace}/{ssm_prefix}/endpoint_bearer_token_link",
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
    url, token = get_endpoint_credentials("ctl-dev", "us-east-1", "api/v1/test")
    assert url == "https://mock-endpoint.example.com/invocations"
    assert token == "fake-bearer-token"  # noqa: S105


@mock_aws
def test_get_endpoint_credentials_uses_correct_ssm_prefix(mock_aws_env):
    _seed_aws(ssm_prefix="api/v2/texter_simulator")
    url, token = get_endpoint_credentials(
        "ctl-dev", "us-east-1", "api/v2/texter_simulator"
    )
    assert url == "https://mock-endpoint.example.com/invocations"
    assert token == "fake-bearer-token"  # noqa: S105


@mock_aws
def test_get_endpoint_credentials_uses_correct_workspace(mock_aws_env):
    _seed_aws(workspace="ctl-prod", ssm_prefix="api/v1/summary")
    url, token = get_endpoint_credentials("ctl-prod", "us-east-1", "api/v1/summary")
    assert url == "https://mock-endpoint.example.com/invocations"
    assert token == "fake-bearer-token"  # noqa: S105

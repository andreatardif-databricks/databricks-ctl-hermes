"""Shared fixtures for endpoint_api tests."""

import sys
import os
import json
import base64
import pytest

# Make Lambda source importable
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))


@pytest.fixture
def make_apigw_event():
    """Factory fixture for API Gateway REST proxy events."""

    def _make(
        path="/api/v1/texter_simulator",
        method="POST",
        body=None,
        base64_encode=False,
        stage="dev",
    ):
        raw_body = body
        is_base64 = False
        if body is not None and base64_encode:
            raw_body = base64.b64encode(body.encode("utf-8")).decode("utf-8")
            is_base64 = True

        return {
            "path": f"/{stage}{path}" if stage else path,
            "httpMethod": method,
            "body": raw_body,
            "isBase64Encoded": is_base64,
            "requestContext": {"stage": stage} if stage else {},
            "headers": {},
        }

    return _make


@pytest.fixture
def mock_aws_env(monkeypatch):
    """Set fake AWS + WORKSPACE env vars to prevent real AWS calls."""
    monkeypatch.setenv("AWS_ACCESS_KEY_ID", "testing")
    monkeypatch.setenv("AWS_SECRET_ACCESS_KEY", "testing")
    monkeypatch.setenv("AWS_SECURITY_TOKEN", "testing")
    monkeypatch.setenv("AWS_SESSION_TOKEN", "testing")
    monkeypatch.setenv("AWS_DEFAULT_REGION", "us-east-1")
    monkeypatch.setenv("WORKSPACE", "ctl-dev")
    monkeypatch.setenv("AWS_REGION", "us-east-1")

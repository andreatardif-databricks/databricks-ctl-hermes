# Endpoint API Router - Business Logic Lambda

> **Migration Status**: Migrated from [wakanda](https://github.com/crisistextline/wakanda) to hermes
> **Migration Date**: January 14, 2026
> **Related Docs**: [Business Logic Lambda Architecture](../../docs/mlops/business-logic-lambda-architecture.md) | [Migration Strategy](../../docs/mlops/convosim-lambda-migration-strategy.md)

## Overview

This Lambda function serves as a **reverse proxy router** for Databricks serving endpoints, providing:
- **API Key Authentication** - Validates requests using API keys from AWS Secrets Manager
- **Guardrails** - Pre/post-processing logic (jailbreak detection, content filtering)
- **Request Transformation** - Formats requests for Databricks ML models
- **Response Processing** - Formats and validates model responses

**Current Endpoints:**
- `/api/v2/texter_simulator` - ConvoSim conversation generation
- `/api/v1/message_monitoring` - Message-level monitoring
- `/api/v1/conversation_monitoring` - Conversation-level monitoring
- `/api/v1/summary/invocation` - Conversation summarization
- `/api/v1/texter_simulator_training` - Training assessment

## Quick Start

```bash
cd lambdas/endpoint_api
make setup    # installs dependencies + pre-commit hooks
make check    # runs lint, format check, and tests (mirrors CI)
```

For detailed setup instructions, daily workflow, and tool explanations, see the **[Development Guide](DEVELOPMENT_GUIDE.md)**.

## Architecture

```
Client -> Function URL -> router(_v2).py -> Business Logic Module -> Databricks Endpoint
                              |                     ^
                              |  (app_request,      |
                              |   endpoint_url,     |
                              |   bearer_token)     |
                              v                     |
                         SSM Parameters -------> Secrets Manager
```

The Lambda is deployed with:
- **Function URL**: Public HTTPS endpoint (`https://<id>.lambda-url.us-east-1.on.aws`)
- **IAM Role**: Access to SSM Parameter Store and Secrets Manager
- **Python 3.12 Runtime**: Dependencies packaged via [UV](https://docs.astral.sh/uv/)

> **Note:** There are two router entry points: `router.py` (used by ctl-dev and ctl-prod) and `router_v2.py` (used by preprod). `router_v2.py` is the newer version with REST API proxy integration support. Both are kept for backward compatibility until all environments are migrated to v2. Each router defines its own `_SSM_PARAMS` with environment-appropriate SSM paths.

## Separation of Concerns

| Layer | Responsibility | Examples |
|-------|---------------|----------|
| **Routers** | HTTP handling, body parsing, credential retrieval, dispatch | `router.py`, `router_v2.py` |
| **Business Logic (BL)** | Domain logic only — guardrails, transformations, model calls | `bl_texter_simulator/`, `bl_summaries/`, etc. |
| **Common Utilities** | Shared infrastructure helpers | `common_utils/aws_config.py` |

**Routers** are responsible for:
- Parsing and validating the request body (JSON decoding, missing-body checks)
- Resolving SSM parameter names and retrieving endpoint credentials via `get_endpoint_credentials()`
- Dispatching to the correct BL handler with a clean `(app_request, endpoint_url, endpoint_bearer_token)` interface

**BL modules** receive pre-parsed inputs and ready-to-use credentials. They have no `boto3` imports and no knowledge of SSM paths, HTTP semantics, or body parsing. This makes them easy to test in isolation.

### SSM Parameter Management

Each router defines an `_SSM_PARAMS` dict with full SSM parameter name templates. `{workspace}` is the only runtime variable, resolved from the `WORKSPACE` env var at dispatch time:

- `router.py` (dev/prod): paths like `/{workspace}/api/v2/texter_simulator/endpoint_url`
- `router_v2.py` (preprod): paths like `/databricks/{workspace}/serving-endpoint/texter_simulator/endpoint_url`

This eliminates the need for build-time sed transformations — preprod parameter names are baked directly into `router_v2.py`.

## Business Logic Modules

Each business logic module follows a standard pattern with a `function_handler` entry point. Modules that call Databricks endpoints receive credentials from the router:

```python
def function_handler(*, app_request, endpoint_url, endpoint_bearer_token) -> dict:
    # 1. Apply pre-processing (guardrails, transformations)
    # 2. Call Databricks serving endpoint
    # 3. Apply post-processing
    # 4. Return formatted response
```

Modules that don't need endpoint credentials (e.g., `bl_conversation_monitoring`) use a simpler signature:

```python
def function_handler(*, app_request) -> dict:
```

### Available Modules

| Module | Path | Description |
|--------|------|-------------|
| `bl_texter_simulator` | `/api/v2/texter_simulator` | ConvoSim conversation generation with guardrails |
| `bl_message_monitoring` | `/api/v1/message_monitoring` | Per-message quality monitoring |
| `bl_conversation_monitoring` | `/api/v1/conversation_monitoring` | Conversation-level quality indicators |
| `bl_summaries` | `/api/v1/summary/invocation` | Conversation summarization |
| `bl_training_final_assessment` | `/api/v1/texter_simulator_training` | Training assessment logic |

### Adding a New Business Logic Module

1. Create new folder: `bl_your_module_name/`
2. Implement `function_handler(*, app_request, endpoint_url, endpoint_bearer_token) -> dict`
3. Add SSM parameter entries to `_SSM_PARAMS` in both `router.py` and `router_v2.py`
4. Add route mapping in both routers' dispatch logic
5. Add SSM parameters and secrets in `convosim_lambda.tf`
6. Add a matching test file in `tests/test_bl_your_module_name.py`
7. Create PR and merge to main

## CI/CD Pipeline

Each deploy workflow runs three jobs in order:

| Job | What it does |
|-----|--------------|
| **Lint** | `ruff check .` and `ruff format --check .` — blocks deploy on violations |
| **Unit tests** | `uv run pytest` — runs the full test suite |
| **Deploy** | Exports pinned deps from `uv.lock`, packages the Lambda, and deploys. Only runs if both lint and tests pass |

Lint and unit tests run **in parallel**; deploy waits for both. Run `make check` locally to mirror CI before pushing.

### Deployment flow

| Trigger | What happens |
|---------|-------------|
| Push to a non-main branch | Deploys to **preprod**, runs smoke tests |
| Merge to main | Deploys to **ctl-dev** immediately (+ smoke tests), then **ctl-prod** after manual approval (+ smoke tests) |

### Workflow files

| Workflow | Trigger | File |
|----------|---------|------|
| Preprod deploy | Push to non-main branch | `.github/workflows/convosim-lambda-deploy-preprod.yml` |
| Dev deploy | Push to main | `.github/workflows/convosim-lambda-deploy-ctl-dev.yml` |
| Prod deploy | Push to main (with approval) | `.github/workflows/convosim-lambda-deploy-ctl-prod.yml` |

## Configuration

Configuration is managed via Terraform in hermes:
- **SSM Parameters**: Databricks endpoint URLs, token ARN references
- **Secrets Manager**: Service principal OBO tokens, API keys
- **Lambda Config**: Function URL, IAM role, timeout, memory

**Config file**: `terraform/accounts/ctl-databricks/ctl-dev/convosim_lambda.tf`

## Security

- **No API Gateway**: Uses Lambda Function URL (simpler, lower latency)
- **Custom Authentication**: API key validation in Lambda code (not AWS IAM)
- **Secrets Management**: All tokens stored in AWS Secrets Manager
- **Least Privilege IAM**: Lambda role only has SSM + Secrets Manager read access

## Migration Notes

This Lambda was migrated from [wakanda](https://github.com/crisistextline/wakanda) as part of DATA-1646:
- Terraform modules now in hermes
- Business logic code in `hermes/lambdas/endpoint_api/`
- GitHub Actions deployment for ctl-dev, preprod, and ctl-prod

See [Migration Strategy Doc](../../docs/mlops/convosim-lambda-migration-strategy.md) for details.

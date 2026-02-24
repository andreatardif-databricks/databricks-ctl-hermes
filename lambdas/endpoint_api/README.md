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

## Architecture

The Lambda is deployed with:
- **Function URL**: Public HTTPS endpoint (`https://<id>.lambda-url.us-east-1.on.aws`)
- **IAM Role**: Access to SSM Parameter Store and Secrets Manager
- **Python 3.12 Runtime**: Dependencies packaged via [UV](https://docs.astral.sh/uv/)

```
Client -> Function URL -> router(_v2).py -> Business Logic Module -> Databricks Endpoint
                                |                                         ^
                         Secrets Manager                                  |
                         SSM Parameters <---------------------------------+
```

> **Note:** There are two router entry points: `router.py` (used by ctl-dev and ctl-prod) and `router_v2.py` (used by preprod). `router_v2.py` is the newer version with REST API proxy integration support. Both are kept for backward compatibility until all environments are migrated to v2.

## Developer Setup

### Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| Python | 3.12.x | `brew install python@3.12` or [python.org](https://www.python.org/) |
| UV | latest | `curl -LsSf https://astral.sh/uv/install.sh \| sh` |
| pre-commit | latest | Installed automatically as a dev dependency |

### First-time setup

```bash
# From the repo root
cd lambdas/endpoint_api

# Install all dependencies (production + dev) into a local .venv
uv sync --group dev

# Install pre-commit hooks (from the repo root)
cd ../..
uv run --project lambdas/endpoint_api pre-commit install
```

This creates a `.venv/` inside `lambdas/endpoint_api/` with everything you need.

### Linting and formatting

This project uses [ruff](https://docs.astral.sh/ruff/) for both linting and formatting. Configuration lives in `pyproject.toml`.

```bash
cd lambdas/endpoint_api

# Check for lint errors
uv run ruff check .

# Auto-fix lint errors where possible
uv run ruff check --fix .

# Check formatting
uv run ruff format --check .

# Apply formatting
uv run ruff format .
```

**Pre-commit hooks** run `ruff check --fix` and `ruff format` automatically on every commit for files under `lambdas/`. If a commit is rejected, the hooks will have already fixed the files — just `git add` the changes and commit again.

#### Ruff rules

The linter extends the default rule set (E, F, W) with:

| Code | Category |
|------|----------|
| I | Import sorting (isort) |
| UP | Python upgrade suggestions |
| B | Bugbear (common pitfalls) |
| S | Security (bandit) |
| C4 | Comprehension simplification |
| TID | Tidy imports |
| A | Built-in shadowing |
| SIM | Code simplification |
| RET | Return statement checks |

### Running tests

```bash
cd lambdas/endpoint_api

# Run all tests
uv run pytest

# Run with coverage
uv run pytest --cov

# Run a specific test file
uv run pytest tests/test_router_v2.py
```

### Package management

Dependencies are declared in `pyproject.toml`, not `requirements.txt`.

```bash
cd lambdas/endpoint_api

# Add a production dependency
uv add requests

# Add a dev-only dependency
uv add --group dev pytest-xdist

# Update the lockfile after manual edits to pyproject.toml
uv lock
```

## CI/CD Pipeline

### On every PR (touching `lambdas/endpoint_api/**`)

| Step | What it does |
|------|--------------|
| Lint | `ruff check .` ensures no lint violations |
| Format | `ruff format --check .` ensures consistent formatting |
| Tests | `pytest --cov` runs the full test suite |

All three must pass before the PR can be merged.

### On push to a non-main branch

The **preprod** deployment workflow triggers:
1. Copies source to a temp build directory
2. Applies SSM parameter path transformations for preprod
3. Installs dependencies via `uv pip install --target ./package -r pyproject.toml`
4. Packages and deploys to the preprod Lambda
5. Runs smoke tests against the live endpoint

### On merge to main

Two deployment workflows trigger in sequence:
1. **ctl-dev**: Deploys immediately, runs smoke tests
2. **ctl-prod**: Requires manual approval via GitHub Environment protection rules, then deploys and runs smoke tests

### Workflow files

| Workflow | Trigger | File |
|----------|---------|------|
| Preprod deploy | Push to non-main branch | `.github/workflows/convosim-lambda-deploy-preprod.yml` |
| Dev deploy | Push to main | `.github/workflows/convosim-lambda-deploy-ctl-dev.yml` |
| Prod deploy | Push to main (with approval) | `.github/workflows/convosim-lambda-deploy-ctl-prod.yml` |

## Business Logic Modules

Each business logic module follows a standard pattern with a `function_handler` entry point:

```python
def function_handler(*, event, workspace, aws_region) -> dict:
    # 1. Retrieve endpoint URL and token from SSM/Secrets Manager
    # 2. Parse and validate incoming request
    # 3. Apply pre-processing (guardrails, transformations)
    # 4. Call Databricks serving endpoint
    # 5. Apply post-processing
    # 6. Return formatted response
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
2. Implement `function_handler(*, event, workspace, aws_region) -> dict`
3. Add route mapping in both `router.py` and `router_v2.py`
4. Add SSM parameters and secrets in `convosim_lambda.tf`
5. Create PR and merge to main

## Configuration

Configuration is managed via Terraform in hermes:
- **SSM Parameters**: Databricks endpoint URLs, token ARN references
- **Secrets Manager**: Service principal OBO tokens, API keys
- **Lambda Config**: Function URL, IAM role, timeout, memory

**Config file**: `terraform/accounts/ctl-databricks/ctl-dev/convosim_lambda.tf`

## Unit Tests

Unit tests verify that each business logic module and the router behave correctly **without** making real AWS or Databricks calls. They run automatically in CI before every deploy, so a failing test will block deployment. This protects production from accidental regressions when you update business logic code.

### Quick Start

From the `lambdas/endpoint_api/` directory:

```bash
# Install test dependencies (only needed once, or after requirements-test.txt changes)
pip install -r requirements-test.txt

# Run the full test suite
python -m pytest

# Run tests for a single module (e.g., texter_simulator)
python -m pytest tests/test_bl_texter_simulator.py

# Run a single test by name
python -m pytest tests/test_bl_texter_simulator.py -k "test_valid_request"
```

A successful run looks like:

```
tests/test_bl_texter_simulator.py::TestTexterSimulator::test_valid_request PASSED
tests/test_bl_texter_simulator.py::TestTexterSimulator::test_missing_messages PASSED
...
============================== 30 passed in 2.50s ==============================
```

If any test shows `FAILED`, the output will tell you what was expected vs. what actually happened. Fix your code until all tests pass before pushing.

### How Tests Are Structured

```
tests/
  conftest.py                              # Shared setup used by all test files
  test_router_v2.py                        # Tests for the request router
  test_bl_texter_simulator.py              # Tests for bl_texter_simulator
  test_bl_message_monitoring.py            # Tests for bl_message_monitoring
  test_bl_conversation_monitoring.py       # Tests for bl_conversation_monitoring
  test_bl_summaries.py                     # Tests for bl_summaries
  test_bl_training_final_assessment.py     # Tests for bl_training_final_assessment
```

Each test file maps 1-to-1 with a business logic module. If you add or change a module, update (or create) its matching test file.

**`conftest.py`** contains shared fixtures — reusable helpers that set up common test data. For example, `make_apigw_event` builds a fake API Gateway event so you don't have to construct one manually in every test, and `mock_aws_env` sets fake AWS credentials to ensure tests never touch real AWS resources.

### Tools We Use

| Tool | What It Does |
|------|-------------|
| [pytest](https://docs.pytest.org/) | Runs the tests and reports pass/fail. It discovers any function starting with `test_` automatically. |
| [moto](https://docs.getmoto.org/) | Fakes AWS services (SSM Parameter Store, Secrets Manager) in memory. This means tests can call `boto3` as usual but nothing real happens. |
| [unittest.mock](https://docs.python.org/3/library/unittest.mock.html) | Replaces real function calls with fake ones. Used to prevent HTTP calls to Databricks endpoints and to control what responses those calls return. |
| [pytest-cov](https://pytest-cov.readthedocs.io/) | Measures code coverage (optional, included in dependencies). |

### What the Tests Cover

- **Input validation** — missing or malformed fields return the correct error response
- **Request routing** — the router dispatches each URL path to the right business logic module
- **Happy path** — valid requests produce correctly shaped responses
- **Error handling** — AWS errors and Databricks failures are handled gracefully

### How CI Uses Tests

The three deploy workflows (`ctl-dev`, `preprod`, `ctl-prod`) each run a `unit-tests` job **before** the deploy job. If any test fails, the deploy is skipped entirely. This means:

1. You can push test-only changes (files in `tests/`, `pytest.ini`, `requirements-test.txt`) without triggering a deploy.
2. Any push that changes business logic code will run tests first — deploy only happens if tests pass.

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

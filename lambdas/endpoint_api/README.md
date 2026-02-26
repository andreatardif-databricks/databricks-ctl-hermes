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

Run `make` with no arguments to see all available targets.

## Developer Setup

### Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| Python | 3.12.x | `brew install python@3.12` or [python.org](https://www.python.org/) |
| UV | latest | `curl -LsSf https://astral.sh/uv/install.sh \| sh` |
| pre-commit | latest | Installed automatically as a dev dependency |

### First-time setup

```bash
cd lambdas/endpoint_api

# Quick setup (recommended)
make setup

# Or manually:
uv sync --group dev
cd ../.. && uv run --project lambdas/endpoint_api pre-commit install
```

This creates a `.venv/` inside `lambdas/endpoint_api/` with everything you need.

### Daily workflow

All commands assume you're in `lambdas/endpoint_api/`.

| Task | Command | What it does |
|------|---------|-------------|
| Auto-fix lint + formatting | `make lint && make format` | Fixes code in place |
| Run tests | `make test` | Runs the full test suite |
| Validate before pushing | `make check` | Lint + format check + tests, no auto-fix (mirrors CI) |
| Re-sync after pulling | `make sync` | Re-installs deps from the lock file |
| Clean slate | `make clean` | Removes `.venv`, caches, `__pycache__` |

**Pre-commit hooks** run `ruff check --fix` and `ruff format` automatically on every commit for files under `lambdas/`. If a commit is rejected, the hooks will have already fixed the files — just `git add` the changes and commit again.

<details>
<summary>Manual commands (without Make)</summary>

```bash
cd lambdas/endpoint_api

# Lint
uv run ruff check .          # check only
uv run ruff check --fix .    # auto-fix

# Format
uv run ruff format --check . # check only
uv run ruff format .         # apply

# Tests
uv run pytest                # all tests
uv run pytest --cov          # with coverage
uv run pytest tests/test_bl_texter_simulator.py           # single file
uv run pytest tests/test_bl_texter_simulator.py -k "test_valid_request"  # single test
```

</details>

### Package management

Dependencies are declared in `pyproject.toml` and pinned in `uv.lock`. The lock file is the **single source of truth** for exact versions — both CI tests (`uv sync`) and deploys (`uv export`) read from it.

```bash
cd lambdas/endpoint_api

# Add a production dependency
uv add requests

# Add a dev-only dependency
uv add --group dev pytest-xdist

# Update the lockfile after manual edits to pyproject.toml
uv lock
```

> **Important**: Always commit `uv.lock` alongside `pyproject.toml` changes. Ruff is pinned to an exact version (`ruff==0.15.2`) in `pyproject.toml` and `.pre-commit-config.yaml` to prevent formatting drift between local, pre-commit, and CI. When upgrading ruff, update both files together.

### Understanding `uv.lock`

Think of `pyproject.toml` as your **shopping list** and `uv.lock` as the **receipt**. The shopping list says "I need pandas" — the receipt says "I got pandas 2.2.3, which also pulled in numpy 1.26.4 and pytz 2024.1." Everyone who uses the receipt gets the exact same items.

**Why does this matter?** Without a lock file, two developers running `pip install pandas` a week apart could get different versions of pandas (or its sub-dependencies), leading to subtle bugs that only happen on one person's machine — or worse, only in production.

**A real example from this project:** We use `ruff>=0.14.2` in `pyproject.toml`. When we first set up the project, UV resolved that to ruff 0.14.2 locally. But when CI ran `uv sync` a few days later, it resolved to ruff 0.15.2 (a new release). Ruff 0.15.2 changed some import sorting rules, so code that passed locally failed the CI lint check. The fix was simple: run `uv sync --group dev` locally to match what CI uses, re-apply the formatting, and pin ruff to an exact version. But the lock file is what prevents this from happening silently — it ensures everyone resolves to the same version.

**Day-to-day, you rarely need to think about it.** Here's when you do:

| Situation | What to do |
|-----------|------------|
| You cloned the repo or pulled new changes | `make sync` — installs exactly what the lock file says |
| You added or changed a dependency in `pyproject.toml` | `uv lock` then `make sync` — regenerates the lock and installs |
| You used `uv add <package>` | Nothing extra — `uv add` updates both `pyproject.toml` and `uv.lock` automatically |
| CI is failing but your code works locally | Run `make sync` — your local `.venv` might be out of sync with the lock file |

**Golden rule**: Always commit `uv.lock` when it changes. It's not a generated artifact you can ignore — it's the file that keeps every environment in sync.

## Separation of Concerns

The codebase follows a clear layered architecture:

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
6. Create PR and merge to main

## Testing

Run `make test` before pushing. If a test fails, the output tells you what was expected vs. what actually happened — fix your code and re-run.

```bash
# Run all tests
make test

# Run a specific test file
uv run pytest tests/test_bl_texter_simulator.py

# Run a single test by name
uv run pytest tests/test_bl_texter_simulator.py -k "test_valid_request"
```

Each test file maps 1-to-1 with a business logic module. If you add or change a module, update (or create) its matching test file.

**`conftest.py`** contains shared fixtures — reusable helpers that set up common test data. For example, `make_apigw_event` builds a fake API Gateway event so you don't have to construct one manually in every test, and `mock_aws_env` sets fake AWS credentials to ensure tests never touch real AWS resources.

## Smoke Tests

Smoke tests run **after every deployment** in CI to verify the Lambda is responding correctly in the live environment. Unlike unit tests (which mock AWS and Databricks), smoke tests send real HTTP requests to the deployed Lambda and validate the response status code, body type, and structure.

They are defined as a reusable [composite action](../../.github/actions/convosim-smoke-tests/) shared by all three deployment workflows (ctl-dev, preprod, ctl-prod).

### File structure

```
smoke_tests/
  smoke_test_config.yml          # Endpoint definitions, timeouts, and validation rules
  payloads/
    texter_simulator.json        # /api/v2/texter_simulator
    message_monitoring.json      # /api/v1/message_monitoring
    summary.json                 # /api/v1/summary/invocation
    conversation_monitoring.json # /api/v1/conversation_monitoring

.github/actions/convosim-smoke-tests/
  action.yml                     # Composite action inputs/outputs
  run_smoke_tests.sh             # Test runner (loops endpoints from config)
```

### How it works

1. The config file (`smoke_test_config.yml`) defines each endpoint's path, payload file, timeout, and validation rules
2. Payloads use `__RUN_ID__` as a placeholder in `conversation_id` and `message_id` fields — this gets replaced with the GitHub Actions run ID at runtime for traceability
3. The test runner loops over all endpoints, invokes each one, and validates the response against the rules in the config
4. Results are output as a markdown summary table in the GitHub Actions run

### Adding a new endpoint to smoke tests

1. **Create a payload file** in `smoke_tests/payloads/your_endpoint.json` with a representative request body. Use `"smoke-test-__RUN_ID__"` in any ID fields so each run is traceable
2. **Add an entry** in `smoke_test_config.yml`:
   ```yaml
   your_endpoint:
     path: /api/v1/your_endpoint
     method: POST
     payload_file: your_endpoint.json
     timeout_seconds: 120
     validation:
       status_code: 200
       body_type: json_object          # json_object or json_array
       body_jq_check: '.some_field'    # optional jq assertion on the response body
   ```
3. **Commit and push** — the smoke tests will run automatically on the next deployment. No workflow changes needed.

### Modifying an existing payload

Edit the JSON file directly in `smoke_tests/payloads/`. The payload is used as-is (after `__RUN_ID__` substitution), so make sure it matches what the endpoint expects. Pre-commit hooks validate JSON syntax automatically.

To change validation rules (expected status code, body type, or jq assertion), edit the endpoint's entry in `smoke_test_config.yml`.

> **Tip**: Changes to `smoke_tests/**` trigger all three deployment workflows, so your updated payloads will be tested against every environment.

## Architecture

The Lambda is deployed with:
- **Function URL**: Public HTTPS endpoint (`https://<id>.lambda-url.us-east-1.on.aws`)
- **IAM Role**: Access to SSM Parameter Store and Secrets Manager
- **Python 3.12 Runtime**: Dependencies packaged via [UV](https://docs.astral.sh/uv/)

```
Client -> Function URL -> router(_v2).py -> Business Logic Module -> Databricks Endpoint
                              |                     ^
                              |  (app_request,      |
                              |   endpoint_url,     |
                              |   bearer_token)     |
                              v                     |
                         SSM Parameters -------> Secrets Manager
```

> **Note:** There are two router entry points: `router.py` (used by ctl-dev and ctl-prod) and `router_v2.py` (used by preprod). `router_v2.py` is the newer version with REST API proxy integration support. Both are kept for backward compatibility until all environments are migrated to v2. Each router defines its own `_SSM_PARAMS` with environment-appropriate SSM paths.

## CI/CD Pipeline

### Jobs

Each deploy workflow runs three jobs in order:

| Job | What it does |
|-----|--------------|
| **Lint** | `ruff check .` and `ruff format --check .` — blocks deploy if code has lint violations or formatting issues. Acts as a safety net for developers without pre-commit hooks. |
| **Unit tests** | `uv run pytest` — runs the full test suite via UV. |
| **Deploy** | Exports pinned deps from `uv.lock`, packages the Lambda, and deploys. Only runs if both lint and tests pass. |

Lint and unit tests run **in parallel**; deploy waits for both. You can run `make check` locally to mirror this exact CI validation before pushing.

### On push to a non-main branch

The **preprod** deployment workflow triggers:
1. Exports pinned production deps from `uv.lock` via `uv export --no-dev --no-hashes`
2. Installs dependencies via `uv pip install --target ./package`
3. Packages and deploys to the preprod Lambda
4. Runs smoke tests against the live endpoint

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

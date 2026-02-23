# Endpoint API Router - Business Logic Lambda

> **Migration Status**: ✅ Migrated from [wakanda](https://github.com/crisistextline/wakanda) to hermes  
> **Migration Date**: January 14, 2026  
> **Related Docs**: [Business Logic Lambda Architecture](../../docs/mlops/business-logic-lambda-architecture.md) | [Migration Strategy](../../docs/mlops/convosim-lambda-migration-strategy.md)

## Overview

This Lambda function serves as a **reverse proxy router** for Databricks serving endpoints, providing:
- 🔐 **API Key Authentication** - Validates requests using API keys from AWS Secrets Manager
- 🛡️ **Guardrails** - Pre/post-processing logic (jailbreak detection, content filtering)
- 🔄 **Request Transformation** - Formats requests for Databricks ML models
- 📊 **Response Processing** - Formats and validates model responses

**Current Endpoints:**
- `/api/v2/texter_simulator` - ConvoSim conversation generation
- `/api/v1/summary/invocation` - Conversation summarization
- `/api/v1/texter_simulator_training` - Training assessment

## Architecture

The Lambda is deployed with:
- **Function URL**: Public HTTPS endpoint (`https://<id>.lambda-url.us-east-1.on.aws`)
- **IAM Role**: Access to SSM Parameter Store and Secrets Manager
- **Python 3.8 Runtime**: With embedded dependencies (requests library)

```
Client → Function URL → router.py → Business Logic Module → Databricks Endpoint
                           ↓                                        ↑
                    Secrets Manager                                 |
                    SSM Parameters ←───────────────────────────────┘
```

## Deployment (Spacelift)

### ✅ New Approach (Hermes + Spacelift)

**Data Scientists**: Update business logic in this directory, create PR → merge to main → Spacelift auto-deploys!

```bash
# 1. Create feature branch
git checkout -b feature/my-business-logic-update

# 2. Update business logic
vim bl_texter_simulator/business_logic.py

# 3. Test locally (optional but recommended)
python -c "import router; print('Syntax OK')"

# 4. Commit and push
git add .
git commit -m "feat: update texter_simulator business logic"
git push origin feature/my-business-logic-update

# 5. Create PR → Review → Merge to main
# Spacelift will automatically deploy to ctl-dev!
```

**Infrastructure managed in**: `terraform/accounts/ctl-databricks/ctl-dev/convosim_lambda.tf`

### ⚠️ Legacy Approach (Wakanda - Deprecated)

<details>
<summary>Click to view legacy deployment instructions (no longer recommended)</summary>

## Prerequisites (Legacy)
- Access to `sso-databricks-workspace-admin` role
- Local feature branch with your changes
- Python > 3.10.0 installed
- OpenTofu 1.10.6+ installed via Homebrew

## Environment Setup
```bash
# Verify AWS credentials and profile (should point to ctl-databricks account with databricks-dev-rw role)
export AWS_PROFILE=<your-databricks-developer-profile>
export TF_AWS_DATABRICKS_WORKSPACE_PROFILE=<your-databricks-developer-profile>
aws sts get-caller-identity

# Verify you're on your feature branch
git status

# Ensure you're in the correct directory
cd ~/provisioning/workspaces/ctl-dev/ai-api-middleware/lambda-endpoint-api/
```

## Installation Steps

- This step is critical since in the current setup, all the required modules are installed in your local. When you run `terragrunt apply` it will deploy these module to the lambda function

```bash
# Install Python dependencies
cd ~/utils/aws_utils/python/src/endpoint_api
pip install --target . requests==2.25.1

# Run deployment
cd <deployment-directory>
terragrunt apply
```

# Deployment

- AI Apps will raise a PR after testing locally. The PR first needs to be merged into `main` branch. Once the changes are merged to main, then deploy the changes to dev and prod lambda using terraform/opentofu
- Deployment is done via terraform, instructions & code are located here:
- for ctl-prod: `~/provisioning/workspaces/ctl-prod/serving-endpoint/endpoint-api`

</details>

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
| `bl_summaries` | `/api/v1/summary/invocation` | Conversation summarization |
| `bl_training_final_assessment` | `/api/v1/texter_simulator_training` | Training assessment logic |

### Adding a New Business Logic Module

1. Create new folder: `bl_your_module_name/`
2. Implement `function_handler(*, event, workspace, aws_region) -> dict`
3. Add route mapping in `router.py`
4. Add SSM parameters and secrets in `convosim_lambda.tf`
5. Create PR and merge to main

## Dependencies

All Python dependencies are **embedded** in this directory (requests library).  
No external layers or requirements.txt installation needed at deployment time.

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
- ✅ Terraform modules now in hermes
- ✅ Business logic code copied to `hermes/lambdas/endpoint_api/`  
- ✅ Spacelift deployment enabled for ctl-dev
- ⏳ ctl-prod migration pending

See [Migration Strategy Doc](../../docs/mlops/convosim-lambda-migration-strategy.md) for details.

---

<details>
<summary>🗂️ Legacy Wakanda Documentation (Archived)</summary>
```bash
# Install Lambda dependencies (if code changes were made)
cd ~/utils/aws_utils/python/src/endpoint_api
pip install --target . requests==2.25.1

# Return to deployment directory
cd ~/provisioning/workspaces/ctl-dev/ai-api-middleware/lambda-endpoint-api/

# Initialize Terragrunt (if needed)
terragrunt init

# Plan the deployment
terragrunt plan

# Apply the changes
terragrunt apply
```

## Troubleshooting

### Provider Schema Errors
```bash
terragrunt init -upgrade
```

### Plugin Timeout Issues
If you encounter "timeout while waiting for plugin to start" errors:

1. **Check for stuck processes:**
   ```bash
   ps aux | grep "terraform-provider-aws" | grep -v grep
   ps aux | grep -E "(terraform|tofu|terragrunt)" | grep -v grep
   ```

2. **Kill stuck processes:**
   ```bash
   kill -9 <process_id>
   ```

3. **Clear cache and retry:**
   ```bash
   rm -rf .terragrunt-cache
   terragrunt plan
   ```

4. **Use extended timeout if needed:**
   ```bash
   TF_PLUGIN_TIMEOUT=300 terragrunt plan
   ```

### State Lock Issues
If you encounter state lock errors:

1. **Check lock details** (shown in error message)
2. **Force unlock** (only if you're sure the lock is stale):
   ```bash
   terragrunt force-unlock <lock-id>
   ```

### Common Issues & Solutions
- **Multiple suspended processes**: Clean up with `pkill terragrunt` and `pkill tofu`
- **AWS provider hangs**: Usually caused by stuck provider processes consuming 100%+ CPU
- **Cache corruption**: Clear with `rm -rf .terragrunt-cache` and reinitialize

## Expected Deployment Behavior

### First-time Deployment
- New Lambda URL will be generated if the naming pattern of lambda function changes in variables.tf

### Code Updates
- In-place updates for code changes only
- Preserves existing Lambda URL
- Typical update time: ~7 seconds

# Development

To add a new business logic function, you need to:
1. Add a new folder in `src/endpoint_api` with the name of the business logic.
2. the business logic function should be named as `function_handler` and should be located in the `main.py` file and should have the following signature: `function_handler(*, event, workspace, aws_region)`.
3. Add a new route in the router file (`src/endpoint_api/router.py`).

</details>

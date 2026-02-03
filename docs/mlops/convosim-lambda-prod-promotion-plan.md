# ConvoSim Lambda Production Promotion Plan

> **Ticket:** DATA-1714  
> **Date:** January 27, 2026  
> **Status:** PR 3 complete, ready for PR4 (GHA workflow)  
> **Last Updated:** February 3, 2026

## Overview

Promote the ConvoSim Lambda from ctl-dev to ctl-prod. All implementation will be done in **Hermes only** (no Wakanda changes). The goal is to enable **Data Science self-service** for business logic and model updates.

**Data Engineering Work Required:**
- ✅ Set up Spacelift stack for ctl-prod environment (PR1 - COMPLETE)
- ✅ Create message_monitoring_llm serving endpoint via Terraform in ctl-prod (PR2 - COMPLETE)
- ✅ Create ctl-prod Lambda infrastructure (Lambda, IAM, SSM parameters) (PR3 - COMPLETE)
- ⏳ Configure GitHub Actions workflow for prod deployments (PR4 - NEXT)

---

## Key Decisions

| Decision | Choice | Rationale |
|----------|--------|----------|
| Infrastructure repository | Hermes only (Wakanda deprecated) | Consolidate infrastructure in one repo |
| Message monitoring endpoint | Dedicated endpoint in ctl-prod | Production isolation, dedicated capacity |
| Model promotion path | DS registers via MLflow in ctl-prod Unity Catalog | Self-serve model management |
| Serving endpoint creation | Data Eng creates via Terraform (borrow Wakanda patterns) | IaC benefits, version control, reproducibility |
| Serving endpoint updates | DS can update model versions via Databricks UI | Flexibility for rapid model iteration |
| PR strategy | 4 PRs: Spacelift, endpoint, Lambda, GHA | Smaller PRs for easier review and testing |

---

## Current State (Dev)

| Component | Location |
|-----------|----------|
| Lambda Terraform | `terraform/accounts/ctl-databricks/ctl-dev/convosim_lambda.tf` |
| GHA Deployment | `.github/workflows/convosim-lambda-deploy-ctl-dev.yml` |
| Lambda Code | `lambdas/endpoint_api/` |
| Spacelift Stack | `terraform/spacelift/ctl-databricks/ctl-dev/` |

### Dev Lambda Configuration

- **Function Name:** `ctl-dev-us-east-1-serving_endpoint-api_router`
- **Runtime:** Python 3.12
- **Endpoints Called:**
  - `texter_simulator_llm_v2` → ctl-dev workspace (`dbc-e9387fef-8cf9`)
  - `message_monitoring_llm` → ctl-datascience workspace (`dbc-6dca8e8f-4084`)

### Prod Databricks Workspace Details

| Parameter | Value |
|-----------|-------|
| Workspace | ctl-prod |
| Workspace ID | 8325806705324807 |
| Databricks Host | `dbc-4c23fcf2-fac4.cloud.databricks.com` |
| texter_simulator URL | `https://dbc-4c23fcf2-fac4.cloud.databricks.com/serving-endpoints/texter_simulator_llm_v2/invocations` |

---

## Implementation Plan (4 PRs)

### PR 1: Create ctl-prod Spacelift Stack ✅ COMPLETE

**Owner:** Data Engineering  
**Effort:** Low  
**Branch:** `DATA-1734/spacelift-ctl-prod`  
**Status:** ✅ Complete

#### Completed Tasks

1. ✅ Created Spacelift stack directory with all config files
2. ✅ Configured stack to track `terraform/accounts/ctl-databricks/ctl-prod`
3. ✅ Set autodeploy=true, configured worker pool and AWS integration
4. ✅ Updated promotion plan with implementation details
5. ✅ Stack bootstrapped and created in Spacelift
6. ✅ Stack is now actively managing ctl-prod infrastructure

---

### PR 2: Create message_monitoring_llm Serving Endpoint ✅ COMPLETE

**Owner:** Data Engineering  
**Effort:** Medium  
**Branch:** `DATA-1734/create-message-monitoring-endpoint`  
**Status:** ✅ Ready for PR/merge

#### Completed Tasks

1. ✅ **Enhanced serving-endpoint module:**
   - Updated `terraform/modules/databricks/serving-endpoint/` to support endpoint creation
   - Added support for workload-based configuration
   - Added lifecycle ignore_changes for DS flexibility
   - Added additional_access_controls support

2. ✅ **Created ctl-prod directory structure:**
   ```
   terraform/accounts/ctl-databricks/ctl-prod/
   ├── backend.tf                    # S3 state backend
   ├── providers.tf                  # Databricks and AWS providers
   ├── variables.tf                  # Input variables
   ├── versions.tf                   # Provider version constraints
   ├── workspace-vars.yaml           # Workspace configuration
   ├── data.tf                       # Data sources for groups
   ├── locals.tf                     # Local values and endpoint URLs
   ├── main.tf                       # Service principal configuration
   ├── serving_endpoint.tf           # message_monitoring_llm endpoint
   └── README.md                     # Documentation
   ```

3. ✅ **Created message_monitoring_llm serving endpoint:**
   - Endpoint name: `message_monitoring_llm`
   - Model: `ctl_prod_presentation.served_models.message_monitoring_llm` version 1
   - Workload: Small / GPU_XLARGE_8
   - Throughput: 0-19000 tokens/sec (0-106 DBU, scale to zero enabled)
   - Service principal: `message-monitoring-endpoint` with CAN_MANAGE
   - OBO token stored in Secrets Manager: `ctl-prod/api/v1/message_monitoring/service-principal-token`
   - Permissions: data-science (CAN_QUERY), data-eng (CAN_VIEW)
   - Lifecycle `ignore_changes = [served_entities]` for DS model version updates

4. ✅ **Documentation:**
   - Created comprehensive README.md
   - Updated promotion plan with implementation details

#### Post-Merge

- Spacelift will automatically deploy endpoint to ctl-prod workspace
- Verify endpoint creation in Databricks UI
- Confirm service principal and OBO token are created

---

### PR 3: Create Lambda Infrastructure ✅ COMPLETE

**Owner:** Data Engineering  
**Effort:** Medium  
**Branch:** `DATA-1734/lambda-infrastructure`  
**Status:** ✅ Complete, ready for merge

#### Completed Tasks

1. ✅ **Added Lambda infrastructure to ctl-prod:**
   - Created `convosim_lambda.tf` in `terraform/accounts/ctl-databricks/ctl-prod/`
   - Updated workspace ID and endpoint URLs for ctl-prod workspace
   - Referenced PR2's message_monitoring service principal and OBO token
   - Lambda name: `ctl-prod-us-east-1-serving_endpoint-api_router`

2. ✅ **Created service principals and OBO tokens:**
   - `texter_simulator_api_router` service principal with CAN_QUERY permission on texter_simulator_llm_v2
   - OBO token stored in Secrets Manager for texter_simulator
   - References message_monitoring service principal from PR2

3. ✅ **Created SSM parameters:**
   - `/ctl-prod-us-east-1/api/v2/texter_simulator/endpoint_url`
   - `/ctl-prod-us-east-1/api/v2/texter_simulator/endpoint_bearer_token_link`
   - `/ctl-prod-us-east-1/api/v1/message_monitoring/endpoint_url`
   - `/ctl-prod-us-east-1/api/v1/message_monitoring/endpoint_bearer_token_link`
   - `/ctl-prod-us-east-1/api/v1/router/router_api_key_arn`

4. ✅ **Created Lambda function:**
   - Runtime: Python 3.12
   - Handler: `router.main`
   - Timeout: 800 seconds
   - Memory: 512 MB
   - Package type: Zip (code deployed via GitHub Actions)
   - Function URL enabled with CORS support
   - IAM permissions for SSM and Secrets Manager access

5. ✅ **Created router API key:**
   - Random 64-character password generated via Terraform
   - Stored in Secrets Manager: `ctl-prod-us-east-1/api/v1/router/router_api_key`
   - ARN referenced in SSM for Lambda access

6. ✅ **Configured endpoint URLs:**
   - Endpoint URLs now centralized in `locals.tf`
   - texter_simulator: `https://dbc-4c23fcf2-fac4.cloud.databricks.com/serving-endpoints/texter_simulator_llm_v2/invocations`
   - message_monitoring: `https://dbc-4c23fcf2-fac4.cloud.databricks.com/serving-endpoints/message_monitoring_llm/invocations`

#### Post-Merge

- Spacelift will automatically deploy Lambda infrastructure to ctl-prod
- Lambda function will be created (code deployment happens via GitHub Actions in PR4)
- Service principals and OBO tokens will be created
- SSM parameters and Secrets Manager secrets will be created
- Verify Lambda function exists in AWS Console
- Verify IAM permissions are correctly configured

---

### PR 4: Create Prod GHA Deployment Workflow ⏳ NEXT

**Owner:** Data Engineering (initial), then DS self-serve  
**Effort:** Low  
**Dependencies:** PR3 must be deployed first (Lambda infrastructure exists)

#### Tasks

1. **Create workflow file:**
   - Copy `.github/workflows/convosim-lambda-deploy-ctl-dev.yml`
   - Rename to `convosim-lambda-deploy-ctl-prod.yml`
   - Update lambda name to: `ctl-prod-us-east-1-serving_endpoint-api_router`

2. **Update environment variables:**
   ```yaml
   env:
     ENVIRONMENT: ctl-prod
     LAMBDA_NAME: ctl-prod-us-east-1-serving_endpoint-api_router
     AWS_REGION: us-east-1
   ```

3. **Configure GitHub Environment:**
   - Create `ctl-prod` environment in GitHub repo settings
   - Add `GH_AWS_ROLE` variable with prod IAM role ARN
   - Configure branch protection rules for prod deployments

4. **Update smoke tests:**
   - Point to prod endpoint URLs
   - Update test assertions for prod environment
   - Verify connectivity to both serving endpoints

5. **Test deployment:**
   - Manually trigger workflow to deploy Lambda code
   - Verify Lambda function is updated successfully
   - Run smoke tests to validate end-to-end functionality

#### Files to Create

| File | Action |
|------|--------|
| `.github/workflows/convosim-lambda-deploy-ctl-prod.yml` | Create (copy and update from ctl-dev) |

#### Notes

- Lambda infrastructure (created in PR3) must be deployed via Spacelift before this workflow can run
- This workflow only deploys Lambda **code**, not infrastructure
- After PR4, DS can self-serve Lambda code updates via PRs to main branch

---

## Architecture Diagram

```
                                  ┌─────────────────────────────────┐
                                  │        GITHUB ACTIONS           │
                                  │ (convosim-lambda-deploy-ctl-prod)│
                                  └─────────────┬───────────────────┘
                                                │ Deploys code
                                                ▼
┌─────────────────┐      ┌───────────────────────────────────────────┐
│   SPACELIFT     │      │             AWS LAMBDA                    │
│ (Infrastructure)│      │  ctl-prod-us-east-1-serving_endpoint-api  │
│                 │      │                                           │
│ Manages:        │      │  ┌─────────────────────────────────────┐ │
│ • Lambda infra  │──────▶│  │ router.py                          │ │
│ • IAM roles     │      │  │   ├── bl_texter_simulator/          │ │
│ • SSM params    │      │  │   ├── bl_message_monitoring/        │ │
│ • Secrets refs  │      │  │   ├── bl_summaries/                 │ │
│                 │      │  │   └── bl_training_final_assessment/ │ │
└─────────────────┘      │  └─────────────────────────────────────┘ │
                         └────────────────┬──────────────────────────┘
                                          │ Calls endpoints
                                          ▼
                         ┌────────────────────────────────────────────┐
                         │         DATABRICKS SERVING ENDPOINTS       │
                         │  (ctl-prod workspace)                      │
                         │  • texter_simulator_llm_v2                 │
                         │  • message_monitoring_llm                  │
                         └────────────────────────────────────────────┘
```

---

## Data Science End-to-End Workflow (Post-Infrastructure)

Once Data Engineering completes the initial infrastructure setup, Data Science can independently manage the following workflows.

### Lambda Code Structure

DS modifies business logic in `lambdas/endpoint_api/`:

```
hermes/lambdas/endpoint_api/
├── router.py                      # Request routing (rarely changes)
├── requirements.txt               # Python dependencies
├── bl_texter_simulator/           # ConvoSim business logic
│   ├── main.py                   # Entry point
│   ├── business_logic.py         # ⭐ Main processing logic
│   ├── config.py                 # ⭐ Guardrail configs
│   ├── input_processing.py       # ⭐ Request parsing, jailbreak detection
│   ├── prompt_generation.py      # ⭐ Prompt templates
│   ├── response_generation.py    # Databricks endpoint calls
│   └── response_processing.py    # ⭐ Output guardrails
├── bl_message_monitoring/         # Message monitoring logic
├── bl_summaries/                  # Summary endpoint logic
└── bl_training_final_assessment/  # Training assessment logic
```

**⭐ = Files DS commonly modifies**

### Workflow 1: Update Lambda Business Logic

**Use Case:** Modify guardrails, prompts, input/output processing, or add new features.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│  1. Clone Hermes repo and create feature branch                             │
│     git checkout -b feature/update-texter-guardrails                        │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  2. Edit business logic files in lambdas/endpoint_api/                      │
│     • bl_texter_simulator/config.py          (guardrail thresholds)         │
│     • bl_texter_simulator/prompt_generation.py (prompt templates)           │
│     • bl_texter_simulator/input_processing.py  (jailbreak detection)        │
│     • bl_message_monitoring/business_logic.py  (monitoring rules)           │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  3. Test locally (optional)                                                 │
│     cd lambdas/endpoint_api && python -m pytest                             │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  4. Create PR → Get review → Merge to main                                  │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  5. GHA auto-deploys to ctl-dev (on merge)                                  │
│     • Packages Lambda code                                                  │
│     • Deploys to ctl-dev-us-east-1-serving_endpoint-api_router              │
│     • Runs smoke tests                                                      │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  6. Validate in dev environment                                             │
│     curl -X POST https://<dev-lambda-url>/api/v2/texter_simulator           │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  7. GHA auto-deploys to ctl-prod (same merge triggers prod workflow)        │
│     • Deploys to ctl-prod-us-east-1-serving_endpoint-api_router             │
│     • Runs prod smoke tests                                                 │
└─────────────────────────────────────────────────────────────────────────────┘
```

**Time to Production:** ~30 minutes (PR review + auto-deploy)

---

### Workflow 2: Update Model Version in Serving Endpoint

**Use Case:** Deploy a new model version to an existing serving endpoint.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│  1. Register new model version in Unity Catalog                             │
│     import mlflow                                                           │
│     mlflow.set_registry_uri("databricks-uc")                                │
│     mlflow.register_model(                                                  │
│         model_uri="runs:/<run_id>/model",                                   │
│         name="ctl_prod_presentation.served_models.texter_simulator_llm"     │
│     )                                                                       │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  2. Update serving endpoint in Databricks UI                                │
│     • Navigate to: Serving → texter_simulator_llm_v2                        │
│     • Edit endpoint → Update model version → Save                           │
│     OR use Databricks SDK:                                                  │
│     w.serving_endpoints.update_config(                                      │
│         name="texter_simulator_llm_v2",                                     │
│         served_entities=[{"entity_version": "3", ...}]                      │
│     )                                                                       │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  3. Validate endpoint is serving new model                                  │
│     curl -X POST https://dbc-4c23fcf2-fac4.cloud.databricks.com/            │
│       serving-endpoints/texter_simulator_llm_v2/invocations                 │
└─────────────────────────────────────────────────────────────────────────────┘
```

**Time to Production:** ~5-10 minutes  
**No Hermes/Terraform changes required**

---

### Workflow 3: Add New API Route/Endpoint

**Use Case:** Add a new business logic module (e.g., `bl_sentiment_analysis`).

```
┌─────────────────────────────────────────────────────────────────────────────┐
│  1. DS registers model in Unity Catalog (ctl-prod)                          │
│     import mlflow                                                           │
│     mlflow.set_registry_uri("databricks-uc")                                │
│     mlflow.register_model(                                                  │
│         model_uri="runs:/<run_id>/model",                                   │
│         name="ctl_prod_presentation.served_models.sentiment_llm"            │
│     )                                                                       │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  2. DS creates Jira ticket for Data Eng with:                               │
│     • Model name in Unity Catalog                                           │
│     • Desired endpoint name (e.g., sentiment_llm)                           │
│     • API route path (e.g., /api/v1/sentiment)                              │
│     • Scaling requirements (min/max throughput)                             │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  3. Data Eng creates serving endpoint + infrastructure                      │
│     • Create serving endpoint in Databricks (Terraform)                     │
│     • Add SSM parameter for endpoint URL                                    │
│     • Add SSM parameter for bearer token link                               │
│     • Create service principal with CAN_QUERY permission                    │
│     • Generate OBO token and store in Secrets Manager                       │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  4. DS adds business logic module in Hermes (self-serve)                    │
│     lambdas/endpoint_api/                                                   │
│     └── bl_sentiment_analysis/                                              │
│         ├── __init__.py                                                     │
│         ├── main.py                                                         │
│         ├── business_logic.py                                               │
│         ├── config.py                                                       │
│         └── ...                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  5. DS updates router.py to include new route                               │
│     routes = {                                                              │
│         "/api/v2/texter_simulator": bl_texter_simulator,                    │
│         "/api/v1/message_monitoring": bl_message_monitoring,                │
│         "/api/v1/sentiment": bl_sentiment_analysis,  # NEW                  │
│     }                                                                       │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  6. DS creates PR → Merge → Auto-deploy via GHA                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

**Time to Production:** Depends on Data Eng capacity

**Data Eng Work (one-time per endpoint):**
- Create serving endpoint in Databricks via Terraform
- Add SSM parameters for endpoint URL and bearer token
- Create service principal with CAN_QUERY permission
- Generate and store OBO token in Secrets Manager
- Update Lambda IAM role permissions if needed

---

### Quick Reference: What Requires Data Eng vs DS Self-Serve

| Task | Owner | How |
|------|-------|-----|
| Update prompts/guardrails | DS ✅ | Edit `bl_*/config.py`, `prompt_generation.py` → PR → merge |
| Update business logic | DS ✅ | Edit `bl_*/business_logic.py` → PR → merge |
| Update model version | DS ✅ | MLflow register → Databricks UI update |
| Add Python dependencies | DS ✅ | Edit `requirements.txt` → PR → merge |
| Register model in Unity Catalog | DS ✅ | MLflow notebook in ctl-prod workspace |
| Create new serving endpoint | Data Eng 🔧 | Terraform (endpoint + SSM + service principal + OBO token) |
| Add new API route (code) | DS ✅ | Add `bl_*/` module + update `router.py` |
| Infrastructure changes | Data Eng 🔧 | Modify Terraform files |

---

## Prerequisites

- [ ] Confirm ctl-prod Databricks workspace is ready
- [ ] Verify `texter_simulator_llm_v2` endpoint exists in ctl-prod (or Data Eng creates it)
- [ ] DS registers `message_monitoring_llm` model in ctl-prod Unity Catalog
- [ ] AWS account access for ctl-prod (same account: `135624721198`)

---

## Success Criteria

1. ✅ Lambda deployed to ctl-prod and accessible via function URL
2. ✅ Lambda successfully calls ctl-prod serving endpoints
3. ✅ GHA workflow auto-deploys on merge to main
4. ✅ Smoke tests pass for all endpoints
5. ✅ DS can self-serve code updates without Data Eng involvement

---

## Data Engineering Work Breakdown

**Overall work required across 3 PRs:**
- Create ctl-prod Terraform infrastructure (Lambda, service principals, SSM parameters, Secrets Manager)
- Set up Spacelift stack for ctl-prod environment with auto-deploy configuration
- Configure GitHub Actions workflow and GitHub Environment for prod deployments
- Create message_monitoring_llm serving endpoint in ctl-prod Databricks workspace
- Test end-to-end Lambda connectivity to Databricks serving endpoints

**Dependencies:** Prerequisites checklist must be complete before starting

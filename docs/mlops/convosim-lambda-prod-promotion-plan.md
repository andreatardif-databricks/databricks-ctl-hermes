# ConvoSim Lambda Production Promotion Plan

> **Ticket:** DATA-1714  
> **Date:** January 27, 2026  
> **Status:** Planning

## Overview

Promote the ConvoSim Lambda from ctl-dev to ctl-prod. All implementation will be done in **Hermes only** (no Wakanda changes). The goal is to enable **Data Science self-service** for business logic and model updates.

**Data Engineering Work Required:**
- Create ctl-prod Terraform infrastructure (Lambda, IAM, SSM parameters, Secrets Manager)
- Set up Spacelift stack for ctl-prod environment
- Configure GitHub Actions workflow for prod deployments
- Create message_monitoring_llm serving endpoint in ctl-prod Databricks
- Set up service principals and OBO tokens for Lambda → Databricks authentication

---

## Key Decisions

| Decision | Choice | Rationale |
|----------|--------|----------|
| Message monitoring endpoint | Dedicated endpoint in ctl-prod | Production isolation, dedicated capacity |
| Model promotion path | DS registers via MLflow in ctl-prod Unity Catalog | Self-serve model management |
| Serving endpoint ownership | Data Eng creates via Terraform | Simpler ownership model, fewer handoffs |
| PR strategy | Keep PRs separate (3 PRs) | Clear separation of concerns |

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

## Implementation Plan (3 PRs)

### PR 1: Create ctl-prod Terraform Infrastructure

**Owner:** Data Engineering  
**Effort:** Medium

#### Tasks

1. **Create directory structure:**
   ```
   terraform/accounts/ctl-databricks/ctl-prod/
   ├── backend.tf
   ├── providers.tf
   ├── variables.tf
   ├── versions.tf
   ├── workspace-vars.yaml
   └── convosim_lambda.tf
   ```

2. **Copy and adapt from ctl-dev:**
   - Update `workspace-vars.yaml` with ctl-prod workspace ID `8325806705324807`
   - Update endpoint URLs to use `dbc-4c23fcf2-fac4.cloud.databricks.com`

3. **Create service principal:**
   - Service principal with OBO token for Lambda → Databricks access
   - Grant `CAN_QUERY` permission on serving endpoints

4. **Create SSM parameters:**
   - `ctl-prod/api/v2/texter_simulator/endpoint_url`
   - `ctl-prod/api/v2/texter_simulator/endpoint_bearer_token_link`
   - `ctl-prod/api/v1/message_monitoring/endpoint_url`
   - `ctl-prod/api/v1/message_monitoring/endpoint_bearer_token_link`

5. **Create Secrets Manager references:**
   - OBO token for texter_simulator
   - OBO token for message_monitoring
   - Router API key

#### Files to Create/Modify

| File | Action |
|------|--------|
| `terraform/accounts/ctl-databricks/ctl-prod/backend.tf` | Create (copy from ctl-dev, update paths) |
| `terraform/accounts/ctl-databricks/ctl-prod/providers.tf` | Create (copy from ctl-dev) |
| `terraform/accounts/ctl-databricks/ctl-prod/variables.tf` | Create (copy from ctl-dev) |
| `terraform/accounts/ctl-databricks/ctl-prod/versions.tf` | Create (copy from ctl-dev) |
| `terraform/accounts/ctl-databricks/ctl-prod/workspace-vars.yaml` | Create (update workspace ID) |
| `terraform/accounts/ctl-databricks/ctl-prod/convosim_lambda.tf` | Create (update endpoints to ctl-prod) |

---

### PR 2: Create ctl-prod Spacelift Stack

**Owner:** Data Engineering  
**Effort:** Low

#### Tasks

1. **Create Spacelift stack directory:**
   ```
   terraform/spacelift/ctl-databricks/ctl-prod/
   ├── main.tf
   ├── backend.tf
   ├── providers.tf
   ├── terraform.tfvars
   └── versions.tf
   ```

2. **Update terraform.tfvars:**
   ```hcl
   stack_name        = "hermes-ctl-databricks-ctl-prod"
   stack_description = "Hermes infrastructure for ctl-databricks/ctl-prod environment"
   repository        = "hermes"
   branch            = "main"
   project_root      = "terraform/accounts/ctl-databricks/ctl-prod"
   autodeploy        = true
   terraform_version = "1.10.6"
   labels            = ["hermes", "ctl-databricks", "ctl-prod", "github"]
   ```

3. **Create/verify IAM role:**
   - Role: `hermes-ctl-databricks-ctl-prod-spacelift-deploy`
   - Or use existing pattern from ctl-dev

#### Files to Create

| File | Action |
|------|--------|
| `terraform/spacelift/ctl-databricks/ctl-prod/main.tf` | Create (copy from ctl-dev) |
| `terraform/spacelift/ctl-databricks/ctl-prod/backend.tf` | Create (copy from ctl-dev) |
| `terraform/spacelift/ctl-databricks/ctl-prod/providers.tf` | Create (copy from ctl-dev) |
| `terraform/spacelift/ctl-databricks/ctl-prod/terraform.tfvars` | Create (update values) |
| `terraform/spacelift/ctl-databricks/ctl-prod/versions.tf` | Create (copy from ctl-dev) |

---

### PR 3: Create Prod GHA Deployment Workflow

**Owner:** Data Engineering (initial), then DS self-serve  
**Effort:** Low

#### Tasks

1. **Create workflow file:**
   - Copy `.github/workflows/convosim-lambda-deploy-ctl-dev.yml`
   - Rename to `convosim-lambda-deploy-ctl-prod.yml`

2. **Update environment variables:**
   ```yaml
   env:
     ENVIRONMENT: ctl-prod
     LAMBDA_NAME: serving_endpoint-api_router
     AWS_REGION: us-east-1
   ```

3. **Configure GitHub Environment:**
   - Create `ctl-prod` environment in GitHub repo settings
   - Add `GH_AWS_ROLE` variable with prod IAM role ARN

4. **Update smoke tests:**
   - Point to prod endpoint URLs

#### Files to Create

| File | Action |
|------|--------|
| `.github/workflows/convosim-lambda-deploy-ctl-prod.yml` | Create (copy and update from ctl-dev) |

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

### PR 1: Terraform Infrastructure (Estimated: 2-3 days)
- Create ctl-prod directory structure with Terraform files
- Configure service principal and OBO token generation
- Set up SSM parameters for both serving endpoints
- Create Secrets Manager secrets and references
- Test Lambda connectivity to Databricks endpoints

### PR 2: Spacelift Stack (Estimated: 0.5 day)
- Copy and adapt Spacelift configuration from ctl-dev
- Verify IAM role permissions for Spacelift
- Configure auto-deploy settings

### PR 3: GHA Workflow (Estimated: 0.5 day)
- Create prod workflow from dev template
- Configure GitHub Environment with AWS credentials
- Update smoke tests for prod endpoints
- Test end-to-end deployment

**Dependencies:** Prerequisites checklist must be complete before starting PR 1

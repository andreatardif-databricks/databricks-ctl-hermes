# ConvoSim Lambda Production Promotion Plan

> **Ticket:** DATA-1714  
> **Date:** January 27, 2026  
> **Status:** Planning

## Overview

Promote the ConvoSim Lambda from ctl-dev to ctl-prod. All implementation will be done in **Hermes only** (no Wakanda changes). The goal is to enable **Data Science self-service** for business logic and model updates after initial infrastructure setup.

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

## Data Science Self-Service Capabilities (Post-Infrastructure)

After infrastructure is deployed, Data Science can self-serve:

| Self-Serve ✅ | How |
|--------------|-----|
| **Lambda business logic** | Edit `bl_texter_simulator/`, `bl_message_monitoring/` → merge PR → auto-deploys via GHA |
| **Model version updates** | Update serving endpoint via Databricks UI or MLflow |
| **Guardrails/prompts** | Edit `config.py`, `prompt_generation.py` in `bl_*` modules |
| **New serving endpoints** | Create via Databricks UI/DAB, then request Hermes integration from Data Eng |

### Lambda Code Structure (DS Modification Points)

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
                         │  • message_monitoring_llm (TBD)            │
                         └────────────────────────────────────────────┘
```

---

## Data Science End-to-End Workflow (Post-Infrastructure)

Once Data Engineering completes the initial infrastructure setup, Data Science can independently manage the following workflows:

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
│  1. Create serving endpoint in Databricks (ctl-prod)                        │
│     • Register model in Unity Catalog                                       │
│     • Create serving endpoint via UI or SDK                                 │
│     • Note the endpoint URL                                                 │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  2. Request Data Eng to add SSM parameters (one-time)                       │
│     • Create Jira ticket with:                                              │
│       - Endpoint name and URL                                               │
│       - API route path (e.g., /api/v1/sentiment)                            │
│     • Data Eng adds to convosim_lambda.tf:                                  │
│       - SSM parameter for endpoint URL                                      │
│       - SSM parameter for bearer token link                                 │
│       - Service principal permissions                                       │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  3. Add business logic module in Hermes (DS self-serve)                     │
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
│  4. Update router.py to include new route                                   │
│     routes = {                                                              │
│         "/api/v2/texter_simulator": bl_texter_simulator,                    │
│         "/api/v1/message_monitoring": bl_message_monitoring,                │
│         "/api/v1/sentiment": bl_sentiment_analysis,  # NEW                  │
│     }                                                                       │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  5. Create PR → Merge → Auto-deploy via GHA                                 │
└─────────────────────────────────────────────────────────────────────────────┘
```

**Time to Production:** 1-2 days (includes Data Eng SSM setup)  
**Data Eng involvement:** One-time SSM/permissions setup per new endpoint

---

### Quick Reference: What Requires Data Eng vs DS Self-Serve

| Task | Owner | How |
|------|-------|-----|
| Update prompts/guardrails | DS ✅ | Edit `bl_*/config.py`, `prompt_generation.py` → PR → merge |
| Update business logic | DS ✅ | Edit `bl_*/business_logic.py` → PR → merge |
| Update model version | DS ✅ | MLflow register → Databricks UI update |
| Add Python dependencies | DS ✅ | Edit `requirements.txt` → PR → merge |
| Create new serving endpoint | DS ✅ | Databricks UI/SDK |
| Add new API route (first time) | Data Eng 🔧 | Add SSM params + service principal in Terraform |
| Add new API route (code) | DS ✅ | Add `bl_*/` module + update `router.py` |
| Infrastructure changes | Data Eng 🔧 | Modify Terraform files |

---

## Open Questions / Decisions Needed

### 1. Message Monitoring Endpoint Location

**Current state:** Dev Lambda calls `message_monitoring_llm` in ctl-datascience workspace.

**Options for Prod:**

| Option | Pros | Cons |
|--------|------|------|
| **A: Share ctl-datascience endpoint** | No new endpoint needed | Cross-workspace latency, shared capacity |
| **B: Create dedicated endpoint in ctl-prod** | Production isolation, dedicated capacity | DS needs to create endpoint + register model |

**Recommendation:** Option B for production isolation. DS creates endpoint via Databricks UI, then Data Eng adds Hermes integration.

### 2. Model Promotion Path

**Question:** How will DS copy/register models to ctl-prod?

**Options:**
- Use Unity Catalog cross-workspace model sharing
- Register models directly in `ctl_prod_presentation.served_models` via MLflow
- Use Databricks Asset Bundles for endpoint + model deployment

**Note:** No Terraform needed for models—only for Lambda + service principal access.

### 3. PR Consolidation

**Question:** Should PR 1 and PR 2 be combined?

Since Spacelift stack and Terraform infra are tightly coupled, consider combining into single PR for simpler review/deployment.

---

## Prerequisites Checklist

- [ ] Confirm ctl-prod Databricks workspace is ready
- [ ] Verify `texter_simulator_llm_v2` endpoint exists in ctl-prod
- [ ] Decide on message_monitoring_llm endpoint location
- [ ] DS registers required models in ctl-prod Unity Catalog
- [ ] Obtain AWS account access for ctl-prod (should be same account: `135624721198`)

---

## Success Criteria

1. ✅ Lambda deployed to ctl-prod and accessible via function URL
2. ✅ Lambda successfully calls ctl-prod serving endpoints
3. ✅ GHA workflow auto-deploys on merge to main
4. ✅ Smoke tests pass for all endpoints
5. ✅ DS can self-serve code updates without Data Eng involvement

---

## Timeline Estimate

| PR | Effort | Dependencies |
|----|--------|--------------|
| PR 1: Terraform Infrastructure | 2-3 days | Prerequisites checklist |
| PR 2: Spacelift Stack | 0.5 day | PR 1 merged |
| PR 3: GHA Workflow | 0.5 day | PR 1 merged, GitHub environment configured |

**Total:** ~3-4 days of Data Eng work

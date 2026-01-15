# ConvoSim Lambda Migration Strategy: Wakanda → Hermes

## Document Information

| Item | Details |
|------|---------|
| **Ticket** | DATA-1646 |
| **Author** | Data Engineering |
| **Date** | January 14, 2026 |
| **Status** | Draft |

## Executive Summary

This document outlines the migration strategy for the **ctl-dev ConvoSim Lambda** (Endpoint API Router) from the Wakanda repository to Hermes. The goal is to enable **Spacelift-driven deployments** so data scientists can deploy business logic changes via PR without requiring data engineer intervention.

## Current State (Wakanda)

### Architecture
```
wakanda/
├── provisioning/
│   ├── workspaces/ctl-dev/ai-api-middleware/
│   │   ├── lambda-endpoint-api/    # Lambda infrastructure
│   │   ├── parameters/              # SSM parameters
│   │   └── secrets/                 # Secrets Manager
│   └── terraform/common/
│       ├── aws-lambda/              # Lambda module
│       ├── aws-ssm-parameter/       # SSM module
│       └── aws-secret-manager/      # Secrets module
└── utils/aws_utils/python/src/endpoint_api/
    ├── router.py                    # Lambda entry point
    ├── bl_texter_simulator/         # Business logic
    ├── bl_summaries/                # Business logic
    ├── bl_training_final_assessment/# Business logic
    └── ...                          # Dependencies
```

### Pain Points
1. **Manual deployment**: Engineers must run Terragrunt locally
2. **Credential dependency**: Requires AWS SSO + Databricks access
3. **Blocking workflow**: Data scientists wait on data engineers
4. **No CI/CD**: Changes aren't automatically validated or deployed

## Target State (Hermes)

### Architecture
```
hermes/
├── terraform/
│   ├── modules/
│   │   ├── compute/lambda/          # Extended: zip + Function URL support
│   │   └── aws-secret-manager/      # Reused: secret storage
│   └── accounts/ctl-databricks/ctl-dev/
│       ├── main.tf                  # Existing resources
│       └── convosim_lambda.tf       # NEW: Lambda configuration
├── lambdas/
│   └── endpoint_api/                # Business logic code
│       ├── router.py
│       ├── bl_texter_simulator/
│       └── ...
└── terraform/spacelift/ctl-databricks/ctl-dev/
    └── main.tf                      # EXISTING: Already tracks ctl-dev folder
```

**Key Insight**: The Spacelift stack already exists and watches `terraform/accounts/ctl-databricks/ctl-dev/`. No additional Spacelift configuration is needed - just add files to the tracked directory and Spacelift will automatically pick them up on merge.

### Benefits
1. **Spacelift deployment**: Merge PR → Auto-deploy
2. **Zero config needed**: Existing Spacelift stack already watches the directory
3. **Self-service**: Data scientists can update business logic directly
4. **Preview runs**: PRs trigger plan-only runs for validation
5. **Audit trail**: All changes tracked in Git + Spacelift

## Migration Approach: Lift and Shift

### Phase 1: Infrastructure Migration (This PR)

**Scope**: Migrate terraform modules and business logic code for ctl-dev only.

#### Step 1: Extend Existing Terraform Modules
Reuse and extend existing hermes modules for consistency and code reuse:

**Extended `terraform/modules/compute/lambda/`**
- Added zip deployment support (previously container-only)
- Added Lambda Function URL with CORS configuration
- New variables: `package_type`, `source_dir`, `handler`, `runtime`, `create_function_url`
- Conditional logic for both Image and Zip package types

**Reused `terraform/modules/aws-secret-manager/`**
- Existing module works perfectly for secret storage
- Called once per secret (OBO token, API key)
- Supports `ignore_secret_changes` for manual rotation

**SSM Parameters**
- Created inline with `aws_ssm_parameter` resources
- No module needed (simple, direct approach)
- Three parameters: endpoint URL, bearer token ARN, API key ARN

**Why reuse existing modules?**
- Eliminates code duplication (saved 600+ lines)
- Follows established hermes patterns
- Makes compute/lambda more versatile for future use cases
- Simpler maintenance and consistency

#### Step 2: Copy Business Logic Code
```
wakanda/utils/aws_utils/python/src/endpoint_api/
    ↓
hermes/lambdas/endpoint_api/
```

#### Step 3: Add Lambda Configuration to ctl-dev Stack
Create `convosim_lambda.tf` in `terraform/accounts/ctl-databricks/ctl-dev/` that:
- **References** existing OBO token from wakanda (via data source)
- **Reads** existing SSM parameters (via data sources - 5 parameters)
- Uses extended `compute/lambda` module with zip deployment
- Matches wakanda's Lambda function naming exactly
- Uses dynamic workspace naming from terraform.tfvars
- Wires up IAM permissions for SSM and Secrets Manager access

**Key Decision: Takeover vs. Create New**
- Lambda: Takeover existing (import command)
- SSM Parameters: Read existing (data sources)
- Secrets: Read existing (data sources)
- Result: Zero new infrastructure, seamless handoff

### Phase 2: Reference Existing Secrets & Parameters

The Lambda requires access to secrets and parameters that **already exist** in AWS (deployed by wakanda).

**OBO Token Secret:**
- **Path**: `ctl-dev-us-east-1/api/v2/texter_simulator/service-principal-token`
- **Deployed By**: Wakanda (provisioning/workspaces/ctl-dev/ai-api-middleware/secrets/)
- **Service Principal**: conversation-simulator-llm-v2 (in ctl-dev workspace)
- **Access Method**: Data source (read-only)

**SSM Parameters (5 total):**
- `/{workspace}/api/v2/texter_simulator/endpoint_url`
- `/{workspace}/api/v2/texter_simulator/endpoint_bearer_token_link`
- `/{workspace}/api/v1/router/router_api_key_arn`
- `/{workspace}/api/v1/summary/endpoint_url`
- `/{workspace}/api/v1/summary/endpoint_bearer_token_link`
- **Deployed By**: Wakanda (provisioning/workspaces/ctl-dev/ai-api-middleware/parameters/)
- **Access Method**: Data sources (read-only)

**Why Data Sources?**
- Parameters/secrets already exist - creating them would fail with conflicts
- Wakanda continues to own these resources
- Hermes only needs read access for the Lambda
- Zero risk of breaking existing infrastructure

**Router API Key:**
Wakanda uses the **same OBO token** for both Databricks auth and router auth (with a TODO to separate them). We maintain this behavior by referencing the same secret for both purposes.

### Phase 3: Declarative Import & Cutover

**Step 1: Declarative Import Blocks (Version-Controlled)**

Instead of manual CLI commands, we use **declarative `import` blocks** in Terraform/OpenTofu HCL. These are:
- ✅ **Version-controlled**: Lives in the codebase, reviewed in PRs
- ✅ **Automatic**: Spacelift executes on first apply
- ✅ **Idempotent**: Becomes a no-op after successful import
- ✅ **Self-documenting**: Clear what resources are being adopted

The import blocks are defined at the top of `convosim_lambda.tf`:

```hcl
import {
  to = module.convosim_lambda.aws_lambda_function.this
  id = "ctl-dev-us-east-1-serving_endpoint-api_router"
}

import {
  to = module.convosim_lambda.aws_iam_role.this
  id = "ctl-dev-us-east-1-serving_endpoint-api_router-lambda"
}

# ... (7 import blocks total for Lambda, IAM, Function URL, CloudWatch)
```

These blocks tell Terraform: "These resources already exist in AWS—adopt them into our state instead of creating new ones."

**Step 2: Deploy via Spacelift**

1. Merge PR to main branch
2. Spacelift automatically detects changes
3. Plan run shows updates to existing Lambda (not creation)
4. Apply run updates Lambda with new configuration
5. Lambda continues using same Function URL (clients unaffected)

**Step 3: Validation**

1. Verify Lambda Function URL still works
2. Test all business logic endpoints (texter_simulator, summary, training)
3. Check CloudWatch logs for errors
4. Confirm SSM parameter and secret reads are working
5. Verify import blocks became no-ops (check Spacelift logs)

**Step 4: Post-Migration Cleanup**

1. Remove import blocks from `convosim_lambda.tf` (they're now no-ops)
2. Remove Lambda from wakanda terraform state: `terraform state rm ...`
3. Document that hermes now owns the Lambda
4. Data scientists can now deploy via PR instead of local terragrunt

**Rollback Plan:**
If issues arise during the first Spacelift apply:
1. Revert the PR to remove import blocks
2. Re-import Lambda back into wakanda state
3. Debug issues before retrying migration

## File Mapping

| Wakanda Source | Hermes Destination | Notes |
|----------------|-------------------|-------|
| `provisioning/terraform/common/aws-lambda/` | `terraform/modules/compute/lambda/` | Extended existing module |
| `provisioning/terraform/common/aws-secret-manager/` | `terraform/modules/aws-secret-manager/` | Reused existing module |
| `provisioning/terraform/common/aws-ssm-parameter/` | Data sources (`data.aws_ssm_parameter`) | Read existing, don't create |
| `utils/aws_utils/python/src/endpoint_api/` | `lambdas/endpoint_api/` | Copied directly |
| `provisioning/workspaces/ctl-dev/ai-api-middleware/` | `terraform/accounts/ctl-databricks/ctl-dev/convosim_lambda.tf` | New config file |

**Implementation Note**: We reused existing hermes modules instead of creating duplicates, which saved 600+ lines of code and maintains consistency with established patterns.

## Configuration Values

### ctl-dev Environment

| Parameter | Value |
|-----------|-------|
| **Region** | us-east-1 |
| **Workspace** | ctl-dev |
| **Workspace Name** | ctl-dev-us-east-1 |
| **Customer** | ctl |
| **Environment** | dev |
| **Lambda Runtime** | python3.8 |
| **Lambda Timeout** | 800 seconds |
| **Lambda Handler** | router.main |
| **Lambda Function Name** | ctl-dev-us-east-1-serving_endpoint-api_router |
| **Function URL** | Enabled (existing URL preserved) |
| **Databricks Workspace** | dbc-e9387fef-8cf9 (ctl-dev workspace) |
| **Databricks Endpoint** | `https://dbc-e9387fef-8cf9.cloud.databricks.com/serving-endpoints/texter_simulator_llm_v2/invocations` |
| **OBO Token Source** | Wakanda secret: `ctl-dev-us-east-1/api/v2/texter_simulator/service-principal-token` |
| **Workspace Naming** | Dynamic from terraform.tfvars: `${workspace_name}-${region}` |

## Risk Mitigation

| Risk | Mitigation |
|------|------------|
| **Lambda URL changes** | Blue/green deployment - run both lambdas in parallel |
| **Secret rotation** | Document manual rotation process |
| **Spacelift permissions** | Verify IAM role has necessary permissions |
| **State conflicts** | Import existing resources carefully |

## Open Questions

1. **Secret management**: Should we import existing secrets or create new ones?
2. **Function URL**: Can we preserve the existing URL, or do clients need to update?
3. **ctl-prod migration**: Timeline for production migration?

## Next Steps

1. ✅ Create branch `DATA-1646/dev-convosim-lambda-migration`
2. ✅ Extended existing compute/lambda module
3. ✅ Copy business logic code
4. ✅ Configure ctl-dev lambda stack (takeover approach)
5. ✅ Fix endpoint URLs and secret references
6. ✅ Convert to data sources (SSM + Secrets)
7. ✅ Match wakanda Lambda naming exactly
8. ✅ Add declarative import blocks (version-controlled)
9. ⏳ Test deployment via Spacelift (imports run automatically)
10. ⏳ Remove import blocks after successful migration
11. ⏳ Document for data science team

## Implementation Summary

The migration successfully reused existing hermes modules:

**Module Extensions:**
- `terraform/modules/compute/lambda/` - Added zip deployment and Function URL support
- Makes the module more versatile for future Lambda deployments (containers or zip)

**Module Reuse:**
- `terraform/modules/aws-ssm-parameter/` - Created for future use (ctl-prod)
- Not used in ctl-dev (data sources instead)

**Infrastructure Takeover Approach:**
- Lambda: Import existing (matches wakanda naming)
- SSM Parameters: Data sources (read existing, don't create)
- Secrets: Data sources (read existing, don't create)
- Workspace naming: Dynamic from terraform.tfvars

**Code Savings:**
- Deleted 3 duplicate modules that would have added 600+ lines
- Maintains consistency with established hermes infrastructure patterns
- Zero risk of infrastructure conflicts
- Seamless handoff from wakanda to hermes

## Appendix: Related Documentation

- [Business Logic Lambda Architecture](./business-logic-lambda-architecture.md)
- [Hermes Spacelift Setup](../setup-awscli-terraform.md)

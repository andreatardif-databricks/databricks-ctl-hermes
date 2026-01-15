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
- **References** existing OBO token from ctl-datascience (via data source)
- Uses `aws-secret-manager` module for router API key only
- Creates inline `aws_ssm_parameter` resources (3 parameters)
- Uses extended `compute/lambda` module with zip deployment
- Wires up IAM permissions for SSM and Secrets Manager access

### Phase 2: Secret Migration (Manual)

The Lambda requires two secrets:
1. **Databricks Service Principal OBO Token** - For model endpoint auth
2. **Router API Key** - For client authentication

**Key Insight**: The OBO token already exists in ctl-datascience!

The serving endpoints live in the **ctl-datascience** workspace, and the `guided_simulations` service principal with OBO token is already managed there:
- **Token Location**: `/databricks/ctl-datascience/guided_simulations/token`
- **Managed By**: `terraform/accounts/ctl-databricks/ctl-datascience/main.tf`
- **Documentation**: `docs/mlops/ml-team-serving-endpoint-access.md`

**What ctl-dev/ctl-prod need:**
- **Reference** the existing OBO token (via data source) - NOT create a duplicate
- **Create** only the router API key (Lambda-specific authentication)

This architecture ensures:
- Single source of truth for OBO tokens (ctl-datascience manages them)
- ctl-dev/ctl-prod stacks are purely for Lambda infrastructure
- Token rotation happens in one place (ctl-datascience)

### Phase 3: Validation & Cutover

1. Deploy new Lambda alongside existing one
2. Validate with test traffic
3. Update DNS/clients to new Function URL
4. Decommission old Lambda in Wakanda

## File Mapping

| Wakanda Source | Hermes Destination | Notes |
|----------------|-------------------|-------|
| `provisioning/terraform/common/aws-lambda/` | `terraform/modules/compute/lambda/` | Extended existing module |
| `provisioning/terraform/common/aws-secret-manager/` | `terraform/modules/aws-secret-manager/` | Reused existing module |
| `provisioning/terraform/common/aws-ssm-parameter/` | Inline `aws_ssm_parameter` resources | No module needed |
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
| **Function URL** | Enabled |
| **Databricks Endpoint** | `https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/texter_simulator/invocations` |
| **OBO Token Source** | ctl-datascience: `/databricks/ctl-datascience/guided_simulations/token` |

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
4. ✅ Configure ctl-dev lambda stack
5. ⏳ Test deployment via Spacelift
6. ⏳ Document for data science team

## Implementation Summary

The migration successfully reused existing hermes modules:

**Module Extensions:**
- `terraform/modules/compute/lambda/` - Added zip deployment and Function URL support
- Makes the module more versatile for future Lambda deployments (containers or zip)

**Module Reuse:**
- `terraform/modules/aws-secret-manager/` - Used as-is for secret storage
- No SSM module needed - inline resources are simpler for this use case

**Code Savings:**
- Deleted 3 duplicate modules that would have added 600+ lines
- Maintains consistency with established hermes infrastructure patterns
- Follows DRY principles and reduces maintenance burden

## Appendix: Related Documentation

- [Business Logic Lambda Architecture](./business-logic-lambda-architecture.md)
- [Hermes Spacelift Setup](../setup-awscli-terraform.md)

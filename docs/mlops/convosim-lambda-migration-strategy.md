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
│   │   ├── aws-secret-manager/      # EXISTING: Reused for secrets
│   │   └── compute/lambda/          # EXTENDED: Added zip + Function URL support
│   └── accounts/ctl-databricks/ctl-dev/
│       ├── main.tf                  # Existing resources
│       └── convosim_lambda.tf       # NEW: Lambda configuration
├── lambdas/
│   └── endpoint_api/                # Business logic code
│       ├── router.py
│       ├── bl_texter_simulator/
│       └── ...
└── terraform/spacelift/ctl-databricks/ctl-dev/
    └── main.tf                      # Stack tracks ctl-dev folder
```

### Benefits
1. **Spacelift deployment**: Merge PR → Auto-deploy
2. **Self-service**: Data scientists can update business logic directly
3. **Preview runs**: PRs trigger plan-only runs for validation
4. **Audit trail**: All changes tracked in Git + Spacelift

## Migration Approach: Lift and Shift

### Phase 1: Infrastructure Migration (This PR)

**Scope**: Migrate terraform modules and business logic code for ctl-dev only.

#### Step 1: Extend Existing Terraform Modules
Reuse and extend existing hermes modules for consistency:
- `terraform/modules/compute/lambda/` - Extended to support Zip deployments and Function URLs
- `terraform/modules/aws-secret-manager/` - Reused as-is for storing secrets
- SSM parameters created inline (no module needed)

#### Step 2: Copy Business Logic Code
```
wakanda/utils/aws_utils/python/src/endpoint_api/
    ↓
hermes/lambdas/endpoint_api/
```

#### Step 3: Add Lambda Configuration to ctl-dev Stack
Create `convosim_lambda.tf` in `terraform/accounts/ctl-databricks/ctl-dev/` that:
- Uses aws-secret-manager module for secrets (OBO token, API key)
- Creates SSM parameters inline (endpoint URLs, token ARN references)
- Uses compute/lambda module for Lambda function with Function URL

### Phase 2: Secret Migration (Manual)

The Lambda requires two secrets that are dynamically generated:
1. **Databricks Service Principal OBO Token** - For model endpoint auth
2. **Router API Key** - For client authentication

**Options:**
- **Option A**: Manually rotate and store tokens in Secrets Manager (one-time)
- **Option B**: Import existing secrets from Wakanda's state
- **Option C**: Use data sources to reference existing secrets

**Recommendation**: Option A - Store long-lived tokens in Secrets Manager manually, then reference them in Terraform. This decouples secret lifecycle from infrastructure.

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
| `provisioning/terraform/common/aws-ssm-parameter/` | Inline resources | No module needed |
| `utils/aws_utils/python/src/endpoint_api/` | `lambdas/endpoint_api/` | Copied directly |
| `provisioning/workspaces/ctl-dev/ai-api-middleware/` | `terraform/accounts/ctl-databricks/ctl-dev/convosim_lambda.tf` | New config file |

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
| **Databricks Endpoint** | `https://dbc-e9387fef-8cf9.cloud.databricks.com/serving-endpoints/texter_simulator_llm_v2/invocations` |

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
2. ✅ Extend existing terraform modules for lambda support
3. ✅ Copy business logic code
4. ✅ Configure ctl-dev lambda stack
5. ⏳ Test deployment via Spacelift
6. ⏳ Document for data science team

## Implementation Notes

### Module Reuse Strategy
Rather than creating duplicate modules, we extended existing hermes modules:
- **compute/lambda**: Added support for Zip deployments and Function URLs (previously container-only)
- **aws-secret-manager**: Used as-is, called multiple times for different secrets
- **SSM parameters**: Created inline in convosim_lambda.tf (simple enough not to warrant a module)

This approach:
- Reduces code duplication (saved 600+ lines)
- Follows established hermes patterns
- Makes modules more versatile for future use cases
- Simplifies maintenance

## Appendix: Related Documentation

- [Business Logic Lambda Architecture](./business-logic-lambda-architecture.md)
- [Hermes Spacelift Setup](../setup-awscli-terraform.md)

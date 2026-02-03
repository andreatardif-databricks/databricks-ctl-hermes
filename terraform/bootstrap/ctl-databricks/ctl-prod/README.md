# CTL-Prod Databricks Workspace Bootstrap

This Terraform configuration creates the foundational credentials for Terraform deployments in the `ctl-prod` Databricks workspace. This **must be applied manually before** Spacelift can auto-deploy workspace infrastructure.

## Purpose

Creates Databricks service principal credentials and stores them in AWS Secrets Manager at:
```
databricks/workspace-tf-tokens/ctl-prod-us-east-1
```

This secret is required by `terraform/accounts/ctl-databricks/ctl-prod/` for authentication.

## Architecture Overview

```
Manual Bootstrap Apply (ONE TIME)
      ↓
┌─────────────────────────────────────────────────┐
│  1. Create Databricks Service Principal         │
│     • Display name: github-actions              │
│     • OBO token (non-expiring)                  │
│     • Added to can-use-pat group                │
│     • Permission to use hermes SP for DABs      │
└──────────────────┬──────────────────────────────┘
                   │
                   ↓ (outputs: token, SP ID, etc.)
┌─────────────────────────────────────────────────┐
│  2. Store Credentials in AWS Secrets Manager    │
│     Path: ctl-prod-us-east-1/github-actions/... │
│     Content: {host, token, SP ID, ...}          │
└──────────────────┬──────────────────────────────┘
                   │
                   ↓
┌─────────────────────────────────────────────────┐
│  3. Spacelift Auto-Deploy Now Possible          │
│     • Reads credentials from Secrets Manager    │
│     • Deploys serving endpoints                 │
│     • Manages workspace infrastructure          │
└─────────────────────────────────────────────────┘
```

## What Gets Created

### 1. Databricks Service Principal
**Module**: `databricks-service-principal`  
**Display Name**: `github-actions`  
**Token Type**: OBO (On-Behalf-Of)  
**Token Lifetime**: 0 (non-expiring)  
**Group Membership**: `can-use-pat`  
**Permissions**: Can use `hermes` service principal for DAB deployments

### 2. AWS Secrets Manager Secret
**Module**: `aws-secret-manager`  
**Secret Name**: `ctl-prod-us-east-1/github-actions/credentials`  
**Encryption**: AWS managed key  
**Recovery Window**: 30 days

**Secret Content**:
```json
{
  "host": "https://dbc-4c23fcf2-fac4.cloud.databricks.com",
  "token": "dapi...",
  "service_principal_id": "...",
  "application_id": "...",
  "display_name": "github-actions"
}
```

## Prerequisites

### 1. Parent Workspace Credentials (Required First!)

Before running this bootstrap, you need workspace admin credentials stored at:
```
databricks/workspace-tf-tokens/ctl-prod-us-east-1
```

If this doesn't exist, create it manually in Secrets Manager with:
```json
{
  "workspace_host": "https://dbc-4c23fcf2-fac4.cloud.databricks.com",
  "workspace_token": "<admin PAT token>"
}
```

### 2. AWS Access
```bash
aws sso login --profile ctl-databricks-workspace-admin
```

### 3. Databricks Access
- Account administrator access to ctl-prod workspace
- Ability to create service principals

### 4. Hermes Service Principal
The `ctl-prod-us-east-1-hermes` service principal must exist (for DAB run_as permissions).

## Deployment

### Step 1: Initialize Terraform

```bash
cd terraform/bootstrap/ctl-databricks/ctl-prod
tofu init
```

### Step 2: Review Configuration

Check `terraform.tfvars`:
```hcl
workspace_name = "ctl-prod"
region         = "us-east-1"
```

### Step 3: Plan

```bash
tofu plan
```

Expected resources:
- `module.github_actions_service_principal` (Databricks SP + OBO token)
- `module.databricks_credentials_secret` (AWS Secrets Manager secret)

### Step 4: Apply

```bash
tofu apply
```

### Step 5: Verify Outputs

```bash
tofu output service_principal_id
tofu output secret_name
```

### Step 6: Enable Spacelift Auto-Deploy

After successful bootstrap:
1. Spacelift stack (from PR1) will detect changes in `terraform/accounts/ctl-databricks/ctl-prod/`
2. Spacelift reads credentials from the newly-created secret
3. Auto-deployment proceeds normally

## Post-Bootstrap

### What Happens Next

1. **PR2 merged** → Spacelift auto-deploys serving endpoints
2. **PR3 merged** → Spacelift auto-deploys Lambda infrastructure
3. **PR4 merged** → GitHub Actions workflow enabled

### Spacelift Authentication Flow

```
Spacelift Run
      ↓
1. Assume AWS IAM Role (hermes-ctl-databricks-spacelift-deploy)
      ↓
2. Read Secret: ctl-prod-us-east-1/github-actions/credentials
      ↓
3. Set DATABRICKS_HOST and DATABRICKS_TOKEN env vars
      ↓
4. Execute: tofu plan/apply in accounts/ctl-prod/
      ↓
5. Creates serving endpoints, service principals, etc.
```

## Troubleshooting

### Error: Secret not found (workspace-tf-tokens)

The parent workspace credentials don't exist. Create them manually:

```bash
aws secretsmanager create-secret \
  --name "databricks/workspace-tf-tokens/ctl-prod-us-east-1" \
  --secret-string '{"workspace_host":"https://dbc-4c23fcf2-fac4.cloud.databricks.com","workspace_token":"<ADMIN_PAT>"}' \
  --profile ctl-databricks-workspace-admin
```

### Error: Service principal "hermes" not found

The hermes service principal doesn't exist. Either:
1. Create it manually in Databricks UI
2. Remove the `run_as_service_principal_ids` from `service-principal.tf`

### Error: Permission denied

You need account-level admin access in ctl-prod workspace.

## Security Notes

- **OBO tokens are non-expiring** - rotate periodically via Terraform
- **Secrets Manager recovery window is 30 days** - deletion is soft
- **Service principal has minimal permissions** - only what's needed for CI/CD
- **Never commit secrets to Git** - always use Secrets Manager

## Maintenance

### Rotating Credentials

```bash
# Re-run bootstrap to rotate OBO token
cd terraform/bootstrap/ctl-databricks/ctl-prod
tofu taint module.github_actions_service_principal.databricks_obo_token.token
tofu apply
```

### Destroying Resources

**WARNING**: This will break all Terraform deployments in ctl-prod!

```bash
tofu destroy
```

## Related Documentation

- [Parent Bootstrap](../README.md) - Account-level infrastructure
- [CTL-Prod Infrastructure](../../accounts/ctl-databricks/ctl-prod/) - Workspace resources
- [Spacelift Stack](../../../spacelift/ctl-databricks/ctl-prod/) - CI/CD configuration

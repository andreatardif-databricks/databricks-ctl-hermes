# GitHub Actions Service Principal - Terragrunt Implementation


**Architecture Summary:** Terragrunt orchestrates a three-phase deployment that creates a Databricks Service Principal with OBO token, stores credentials in AWS Secrets Manager, and configures GitHub OIDC authentication, enabling GitHub Actions workflows to securely authenticate to Databricks without hardcoded credentials.

```
┌─────────────────────────────────────────────────────────────────────────┐
│                        SETUP PHASE (One-time)                           │
└─────────────────────────────────────────────────────────────────────────┘

1. Create Service Principal + OBO Token
   ┌──────────────────────────┐
   │ terragrunt apply         │
   │ service-principal/       │
   └────────────┬─────────────┘
                │
                ▼
   ┌──────────────────────────────────────┐
   │ Databricks Workspace                 │
   │ • Service Principal created          │
   │ • OBO Token generated                │
   │ • Added to can-use-pat group         │
   └────────────┬─────────────────────────┘
                │
                │ outputs: SP ID, token, host
                ▼

2. Store Credentials in AWS Secrets Manager
   ┌──────────────────────────┐
   │ terragrunt apply         │
   │ secret-manager/          │
   │ (depends on step 1)      │
   └────────────┬─────────────┘
                │
                ▼
   ┌──────────────────────────────────────────────────────┐
   │ AWS Secrets Manager                                  │
   │ Secret: ctl-dev-us-east-1/...github-actions/creds   │
   │ Content: {                                           │
   │   "host": "https://...",                             │
   │   "token": "dapi...",                                │
   │   "service_principal_id": "...",                     │
   │   "application_id": "...",                           │
   │   "display_name": "..."                              │
   │ }                                                    │
   └────────────┬─────────────────────────────────────────┘
                │
                │ outputs: secret ARN
                ▼

3. Create GitHub OIDC + IAM Role
   ┌──────────────────────────┐
   │ terragrunt apply         │
   │ github-oidc/             │
   │ (depends on step 2)      │
   └────────────┬─────────────┘
                │
                ▼
   ┌────────────────────────────────────────────────────┐
   │ AWS IAM                                            │
   │ • OIDC Provider: token.actions.githubusercontent.com│
   │ • IAM Role: ctl-dev-us-east-1-github-actions       │
   │ • Policy: Allow reading the secret                 │
   └────────────┬───────────────────────────────────────┘
                │
                │ outputs: role ARN
                ▼

┌─────────────────────────────────────────────────────────────────────────┐
│                    RUNTIME PHASE (Every GitHub Action run)              │
└─────────────────────────────────────────────────────────────────────────┘

4. GitHub Actions Workflow Starts
   ┌──────────────────────────────────────┐
   │ GitHub Actions Runner                │
   │ • Workflow triggered (push/PR/manual)│
   │ • Has OIDC token from GitHub         │
   └────────────┬─────────────────────────┘
                │
                │ OIDC token
                ▼

5. Assume AWS IAM Role (OIDC)
   ┌──────────────────────────────────────┐
   │ aws-actions/configure-aws-credentials│
   │ • Presents GitHub OIDC token         │
   │ • Requests to assume IAM role        │
   └────────────┬─────────────────────────┘
                │
                ▼
   ┌──────────────────────────────────────┐
   │ AWS STS (Security Token Service)     │
   │ • Validates GitHub OIDC token        │
   │ • Verifies repo/org/branch match     │
   │ • Issues temporary AWS credentials   │
   └────────────┬─────────────────────────┘
                │
                │ Temporary credentials (15min - 12hrs)
                ▼

6. Retrieve Databricks Credentials
   ┌──────────────────────────────────────┐
   │ AWS Secrets Manager API              │
   │ GET /secret/ctl-dev-us-east-1/...    │
   └────────────┬─────────────────────────┘
                │
                ▼
   ┌──────────────────────────────────────┐
   │ JSON Response                        │
   │ {                                    │
   │   "host": "https://dbc-xxx...",      │
   │   "token": "dapi123...",             │
   │   ...                                │
   │ }                                    │
   └────────────┬─────────────────────────┘
                │
                │ Parse JSON, extract values
                ▼

7. Set Environment Variables
   ┌──────────────────────────────────────┐
   │ export DATABRICKS_HOST="..."         │
   │ export DATABRICKS_TOKEN="..."        │
   └────────────┬─────────────────────────┘
                │
                ▼

8. Run Databricks Asset Bundle (DAB)
   ┌──────────────────────────────────────┐
   │ databricks bundle deploy             │
   │ • Uses env vars for authentication   │
   │ • Deploys jobs/pipelines/notebooks   │
   └────────────┬─────────────────────────┘
                │
                ▼
   ┌──────────────────────────────────────┐
   │ Databricks Workspace                 │
   │ • Validates OBO token                │
   │ • Executes deployment                │
   │ • Returns success/failure            │
   └──────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────┐
│                         SECURITY LAYERS                                 │
└─────────────────────────────────────────────────────────────────────────┘

Layer 1: GitHub OIDC
├─ Only specific repo can request tokens
├─ Only specific branches/tags allowed
└─ Short-lived tokens (minutes)

Layer 2: AWS IAM Role
├─ Trust policy validates GitHub identity
├─ Temporary credentials (configurable expiry)
└─ Least privilege (only read specific secret)

Layer 3: AWS Secrets Manager
├─ Encrypted at rest (KMS)
├─ Encrypted in transit (TLS)
└─ Access logged in CloudTrail

Layer 4: Databricks OBO Token
├─ Workspace-level scope only
├─ Service Principal permissions (limited)
└─ Can be rotated without code changes

## 🎯 Overview

This setup uses Terragrunt and existing Wakanda module architecture to create:
1. **Databricks Service Principal** - For GitHub Actions
2. **OBO Token** - On-Behalf-Of token for workspace-level authentication
3. **AWS Secrets Manager Secret** - Securely store Service Principal credentials
4. **GitHub OIDC Provider** - Passwordless AWS authentication
5. **IAM Role** - Role that GitHub Actions can assume

## 📁 File Structure & Descriptions

### Root Directory Files

| File | Purpose | Description |
|------|---------|-------------|
| `providers.tf` | AWS Provider Configuration | Configures AWS provider with region and profile settings |
| `versions.tf` | Terraform Version Constraints | Specifies required Terraform and provider versions |
| `variables.tf` | Variable Definitions | Defines all input variables with validation rules |
| `terraform.tfvars` | Variable Values | Sets actual values for variables (profile, region, etc.) |
| `locals.tf` | Local Values | Computed values and common tags used across resources |
| `outputs.tf` | Output Definitions | Exposes important values like role ARNs and bucket names |
| `s3.tf` | S3 State Bucket | Creates S3 bucket for Terraform remote state storage |
| `kms.tf` | KMS Encryption | (Optional) Creates KMS keys for enhanced encryption |
| `spacelift.tf` | Spacelift IAM Role | Creates IAM role for Spacelift deployment automation |

### `ctl-dev/` Subdirectory

Workspace-specific configuration for the `ctl-dev` Databricks workspace.

| File | Purpose | Description |
|------|---------|-------------|
| `backend.tf` | Remote State Backend | Configures S3 backend for state storage |
| `providers.tf` | Provider Configuration | AWS and Databricks provider setup |
| `data.tf` | Data Sources | Fetches existing AWS/Databricks resources |
| `variables.tf` | Input Variables | Workspace-specific variable definitions |
| `terraform.tfvars` | Variable Values | Actual values for ctl-dev workspace |
| `locals.tf` | Local Computations | Workspace-specific computed values |
| `service-principal.tf` | Service Principal | Creates Databricks service principal with OBO token |
| `secret-manager.tf` | Secrets Manager | Stores Databricks credentials in AWS Secrets Manager |
| `secrets.tf` | Secret Values | Manages secret content and rotation |
| `outputs.tf` | Workspace Outputs | Exposes service principal ID, secret ARN, etc. |

### Key Configuration Files

#### `spacelift.tf` - Deployment Role Setup
**Purpose**: Creates IAM role for Spacelift (CI/CD platform) to deploy infrastructure.

**What it does**:
- ✅ Creates IAM role that Spacelift can assume
- ✅ Sets up trust policy with external ID validation
- ✅ Attaches deployment permissions (admin or custom)
- ❌ Does NOT trigger actual Spacelift deployment (just role setup)

**Usage**: Future deployments via Spacelift will use this role.

#### `ctl-dev/service-principal.tf` - Databricks Authentication
**Purpose**: Creates service principal for GitHub Actions to authenticate to Databricks.

**What it creates**:
- Databricks service principal with display name `github-actions`
- Non-expiring OBO (On-Behalf-Of) token
- Membership in PAT users group

#### `ctl-dev/secret-manager.tf` - Credential Storage
**Purpose**: Securely stores Databricks credentials in AWS Secrets Manager.

**What it stores**:
```json
{
  "host": "https://xxx.cloud.databricks.com",
  "token": "dapi...",
  "service_principal_id": "...",
  "application_id": "...",
  "display_name": "github-actions"
}
```

**Secret path**: `ctl-dev-us-east-1/github-actions/credentials`

# CTL-Dev Databricks Service Principal & Secrets Manager

This Terraform configuration creates a Databricks service principal for GitHub Actions and stores its credentials securely in AWS Secrets Manager for the `ctl-dev` workspace.

## Architecture Overview

```
Terraform Apply
      ↓
┌─────────────────────────────────────────────────┐
│  1. Create Databricks Service Principal         │
│     • Display name: github-actions              │
│     • OBO token (non-expiring)                  │
│     • Added to can-use-pat group                │
└──────────────────┬──────────────────────────────┘
                   │
                   ↓ (outputs: token, SP ID, etc.)
┌─────────────────────────────────────────────────┐
│  2. Store Credentials in AWS Secrets Manager    │
│     Path: ctl-dev-us-east-1/github-actions/...  │
│     Content: {host, token, SP ID, ...}          │
└─────────────────────────────────────────────────┘
```

## What Gets Created

### 1. Databricks Service Principal
**Module**: `databricks-service-principal`  
**Display Name**: `github-actions`  
**Token Type**: OBO (On-Behalf-Of)  
**Token Lifetime**: 0 (non-expiring)  
**Group Membership**: `can-use-pat`

### 2. AWS Secrets Manager Secret
**Module**: `aws-secret-manager`  
**Secret Name**: `ctl-dev-us-east-1/github-actions/credentials`  
**Encryption**: AWS managed key  
**Recovery Window**: 30 days

**Secret Content**:
```json
{
  "host": "https://xxx.cloud.databricks.com",
  "token": "dapi...",
  "service_principal_id": "...",
  "application_id": "...",
  "display_name": "github-actions"
}
```

## Prerequisites

1. **AWS Access**: SSO access to ctl-databricks account
   ```bash
   aws sso login --profile ctl-databricks-sso-administrator-access
   ```

2. **Databricks Access**: Account administrator access to ctl-dev workspace

3. **GitHub OIDC Provider**: Must be created in parent bootstrap configuration
   - Located at: `terraform/bootstrap/ctl-databricks/github-oidc.tf`
   - Creates IAM role that GitHub Actions can assume

4. **Terraform Backend**: S3 bucket for remote state
   - Created by parent bootstrap configuration

## Deployment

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
## Deployment

### Step 1: Initialize Terraform

```bash
cd terraform/bootstrap/ctl-databricks/ctl-dev
terraform init
```

### Step 2: Review Configuration

Check `terraform.tfvars` and adjust if needed:
```hcl
workspace_id = "ctl-dev"
aws_region   = "us-east-1"
```

### Step 3: Plan

```bash
terraform plan
```

### Step 4: Apply

```bash
terraform apply
```

### Step 5: Verify Outputs

```bash
terraform output databricks_service_principal_id
terraform output secret_arn
```

## GitHub Actions Usage

### Runtime Flow

```
GitHub Actions Workflow
      ↓
1. Assume AWS IAM Role (via OIDC)
      ↓
2. Retrieve Secret from Secrets Manager
      ↓
3. Set DATABRICKS_HOST and DATABRICKS_TOKEN env vars
      ↓
4. Run databricks CLI commands
```

### Example Workflow

```yaml
name: Deploy to Databricks

on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    permissions:
      id-token: write  # Required for OIDC
      contents: read
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Configure AWS credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::135624721198:role/github-actions
          aws-region: us-east-1
      
      - name: Get Databricks credentials
        id: databricks
        run: |
          SECRET=$(aws secretsmanager get-secret-value \
            --secret-id ctl-dev-us-east-1/github-actions/credentials \
            --query SecretString --output text)
          
          echo "DATABRICKS_HOST=$(echo $SECRET | jq -r '.host')" >> $GITHUB_ENV
          echo "DATABRICKS_TOKEN=$(echo $SECRET | jq -r '.token')" >> $GITHUB_ENV
      
      - name: Deploy to Databricks
        run: |
          databricks bundle deploy --target dev
```

## Token Rotation

The OBO token is configured to never expire (`lifetime_seconds = 0`). If you need to rotate it:

```bash
# Simply re-apply Terraform
terraform apply

# Terraform will:
# 1. Generate a new OBO token
# 2. Update the secret in Secrets Manager
# 3. GitHub Actions will use the new token automatically
```

## Modules

### databricks-service-principal

**Location**: `terraform/modules/databricks-service-principal/`

**Purpose**: Creates Databricks service principal with OBO token

**Key Variables**:
- `display_name`: Service principal name
- `obo_token_lifetime_seconds`: Token expiration (0 = never)
- `add_to_pat_group`: Add to can-use-pat group

**Outputs**:
- `service_principal_id`
- `application_id`
- `obo_token`
- `display_name`

### aws-secret-manager

**Location**: `terraform/modules/aws-secret-manager/`

**Purpose**: Manages AWS Secrets Manager secrets

**Key Variables**:
- `secret_name`: Secret path
- `secret_value`: JSON content
- `recovery_window_days`: Days before permanent deletion
- `ignore_secret_changes`: Whether Terraform manages updates

**Outputs**:
- `secret_id`
- `secret_arn`
- `secret_name`

## File Structure

```
ctl-dev/
├── backend.tf              # S3 backend configuration
├── data.tf                 # Data sources (current workspace)
├── locals.tf               # Local values and computed variables
├── providers.tf            # AWS and Databricks providers
├── service-principal.tf    # Service principal module
├── secret-manager.tf       # Secrets Manager module
├── secrets.tf              # Secret content configuration
├── outputs.tf              # Output values
├── variables.tf            # Input variables
├── terraform.tfvars        # Variable values
└── versions.tf             # Terraform version constraints
```

## Security

### Encryption
- **At Rest**: AWS managed encryption key (`aws/secretsmanager`)
- **In Transit**: TLS 1.2+

### Access Control
- **AWS**: IAM role with least privilege (read-only on specific secret)
- **Databricks**: Service principal with workspace-level scope
- **Audit**: All access logged in CloudTrail

### Token Management
- **Lifetime**: Non-expiring (can be changed via `obo_token_lifetime_seconds`)
- **Rotation**: Managed by Terraform (`ignore_secret_changes = false`)
- **Scope**: Limited to ctl-dev workspace only

## Troubleshooting

### Error: "Service Principal already exists"

```bash
# Import existing service principal
terraform import module.github_actions_service_principal.databricks_service_principal.this <service-principal-id>
```

### Error: "Secret already exists"

```bash
# Import existing secret
terraform import module.databricks_credentials_secret.aws_secretsmanager_secret.this <secret-name>
```

### Error: "Access Denied" to Secrets Manager

Ensure the GitHub OIDC provider and IAM role are created:
```bash
cd ../  # Go to parent directory
terraform apply  # Apply parent bootstrap first
```

## Maintenance

### Update Service Principal Token

```bash
terraform apply
# Terraform will detect the change and update the secret
```

### Change Token Expiration

Edit `service-principal.tf`:
```hcl
obo_token_lifetime_seconds = 63072000  # 2 years
```

Then apply:
```bash
terraform apply
```

## Related Documentation

- [Parent Bootstrap](../README.md) - Bootstrap infrastructure setup
- [Databricks Service Principal Module](../../modules/databricks-service-principal/)
- [AWS Secrets Manager Module](../../modules/aws-secret-manager/)

## Support

For questions or issues:
- Data Engineering Team: `#data-engineering` Slack channel
- GitHub: Open an issue in the `CrisisTextLine/hermes` repository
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

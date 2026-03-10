# Bootstrap Terraform

This folder contains bootstrap terraform configurations for each AWS account. Bootstraps create foundational resources like S3 buckets, IAM roles, and KMS keys that other terraform configurations depend on.

## State Management

All bootstrap state is centralized in the `hermes-shared-infra-terraform-state` S3 bucket in the shared-infra account (905418297396). This enables team collaboration - anyone with shared-infra access can run plan/apply.

| Account | State Key |
|---------|-----------|
| ca-primary | `bootstrap/ca-primary/terraform.tfstate` |
| ctl-databricks | `bootstrap/ctl-databricks/terraform.tfstate` |
| data-sandbox | `bootstrap/data-sandbox/terraform.tfstate` |
| preprod | `bootstrap/preprod/terraform.tfstate` |
| prod | `bootstrap/prod/terraform.tfstate` |
| shared-infra | `bootstrap/shared-infra/terraform.tfstate` |
| us-staging | `bootstrap/us-staging/terraform.tfstate` |

## Prerequisites

1. **AWS SSO Authentication**
   ```bash
   aws-devops
   aws-sso login --sso central-sso
   devops-cli aws login
   ```

2. **OpenTofu installed** (or Terraform)
   ```bash
   brew install opentofu
   ```

## Updating an Existing Bootstrap

To make changes to an already bootstrapped account:

```bash
# 1. Navigate to the bootstrap folder
cd terraform/bootstrap/<account-name>

# 2. Initialize (uses shared-infra credentials for state)
AWS_PROFILE=shared-infra tofu init

# 3. Review planned changes
AWS_PROFILE=shared-infra tofu plan

# 4. Apply changes (requires target account credentials for resources)
AWS_PROFILE=<account-name> tofu apply
```

### Example: Adding a new IAM role to ctl-databricks

```bash
cd terraform/bootstrap/ctl-databricks

# Initialize with shared-infra (for state access)
AWS_PROFILE=shared-infra tofu init

# Plan - uses ctl-databricks profile for resource access
AWS_PROFILE=ctl-databricks tofu plan

# Apply
AWS_PROFILE=ctl-databricks tofu apply
```

## Adding a New Account Bootstrap

To bootstrap a new AWS account:

### 1. Create the bootstrap folder structure

```bash
# Create new bootstrap folder
mkdir -p terraform/bootstrap/<new-account-name>

# Copy from an existing bootstrap as template
cp terraform/bootstrap/us-staging/*.tf terraform/bootstrap/<new-account-name>/
```

### 2. Update the configuration files

**versions.tf** - Update the state key:
```hcl
terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket  = "hermes-shared-infra-terraform-state"
    key     = "bootstrap/<new-account-name>/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}
```

**providers.tf** - Update the AWS profile:
```hcl
provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile
}
```

**terraform.tfvars** - Update account-specific values:
```hcl
aws_profile  = "<new-account-name>"
aws_region   = "us-east-1"
project_name = "hermes"
environment  = "<new-account-name>"
```

**locals.tf** - Update any account-specific locals.

### 3. Initialize and apply

```bash
cd terraform/bootstrap/<new-account-name>

# Initialize (creates state file in S3)
AWS_PROFILE=shared-infra tofu init

# Plan
AWS_PROFILE=<new-account-name> tofu plan

# Apply
AWS_PROFILE=<new-account-name> tofu apply
```

### 4. Commit and create PR

```bash
git checkout -b feat/bootstrap-<new-account-name>
git add terraform/bootstrap/<new-account-name>/
git commit -m "feat(bootstrap): Add bootstrap for <new-account-name> account"
git push -u origin feat/bootstrap-<new-account-name>
gh pr create
```

## Common Bootstrap Resources

Bootstraps typically create:

| Resource | Purpose |
|----------|---------|
| S3 bucket | Terraform state storage for account workloads |
| KMS key | Encryption for sensitive resources |
| IAM roles | Spacelift, GitHub OIDC, cross-account access |
| OIDC provider | GitHub Actions authentication |

## Troubleshooting

### State lock errors
If you encounter state lock errors, another operation may be in progress. Wait and retry, or if the lock is stale:
```bash
AWS_PROFILE=shared-infra tofu force-unlock <lock-id>
```

### Permission denied on state
Ensure you're authenticated to the shared-infra account:
```bash
aws sts get-caller-identity --profile shared-infra
```

### Provider credential errors
Bootstrap operations need two sets of credentials:
- **shared-infra**: For reading/writing state (S3 backend)
- **target account**: For creating resources

The provider uses the profile from `terraform.tfvars`, while the backend uses the profile from your environment.

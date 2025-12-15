# Bootstrap Infrastructure for Preprod Account

This directory contains the bootstrap Terraform configuration for the `preprod` AWS account. This infrastructure must be created **before** any other resources in this account.

## Overview

The bootstrap configuration creates the foundational infrastructure needed for managing Terraform state and deploying resources to the preprod account, including:

- **S3 Bucket**: Secure storage for Terraform state files
- **IAM Roles**: 
  - Spacelift deployment role (full permissions for infrastructure deployment)
  - Developer read-only role (for local planning)
- **GitHub OIDC Provider**: For CI/CD authentication
- **KMS Keys** (optional): For enhanced state file encryption

## AWS Account Details

- **Account Name**: preprod
- **Account ID**: `533267194638`
- **Region**: us-east-1
- **Purpose**: Pre-production environment for testing infrastructure changes

## Prerequisites

Before running this bootstrap:

1. **AWS Access**: You need administrator access to the preprod account
   - Configure SSO: `aws sso login --profile preprod-sso-administrator-access`

2. **Terraform/OpenTofu**: Version 1.0 or higher installed locally

3. **GitHub Repository Access**: For OIDC provider configuration

## Initial Setup

### 1. Configure Variables

The `terraform.tfvars` file is pre-configured with sensible defaults:

```hcl
aws_profile = "preprod-sso-administrator-access"
aws_region  = "us-east-1"
project_name = "hermes"
environment  = "preprod"
```

Review and modify if needed for your specific use case.

### 2. Initialize and Apply

```bash
# Initialize Terraform
tofu init

# Review the planned changes
tofu plan

# Apply the configuration (requires admin access)
tofu apply
```

### 3. Configure Backend for Future Use

After the bootstrap is applied, you can configure other Terraform projects to use this S3 backend:

```hcl
terraform {
  backend "s3" {
    bucket = "hermes-preprod-terraform-state"
    key    = "path/to/your/state.tfstate"
    region = "us-east-1"
    
    # Optional: Use KMS encryption if enabled
    # kms_key_id = "alias/hermes-preprod-terraform-state"
  }
}
```

## Outputs

After applying, the configuration provides these outputs:

- `spacelift_deploy_role_arn`: ARN for the Spacelift deployment role
- `terraform_state_bucket_id`: S3 bucket name for Terraform state
- `github_actions_role_arn`: ARN for GitHub Actions authentication

## Security Considerations

- The Spacelift deployment role uses a custom policy with least-privilege permissions
- S3 bucket has versioning enabled and is not publicly accessible
- Optional KMS encryption available for state files
- OIDC authentication for GitHub Actions (no static credentials)

## Maintenance

### Updating the Bootstrap

If you need to modify the bootstrap configuration:

```bash
# Make your changes to the .tf files
# Review the changes
tofu plan

# Apply updates
tofu apply
```

### Destroying the Bootstrap (CAUTION!)

Only destroy if you're decommissioning the account:

```bash
# First, ensure all dependent infrastructure is removed
# Then destroy the bootstrap
tofu destroy
```

## Support

For questions or issues, contact the Data Engineering team or refer to the Hermes documentation.

# Bootstrap Infrastructure for CA Primary Account

This directory contains the bootstrap Terraform configuration for the `ca-primary` AWS account. This infrastructure must be created **before** any other resources in this account.

## Overview

The bootstrap configuration creates the foundational infrastructure needed for managing Terraform state and deploying resources to the ca-primary account, including:

- **S3 Bucket**: Secure storage for Terraform state files
- **IAM Roles**: 
  - Spacelift deployment role (full permissions for infrastructure deployment)
  - Developer read-only role (for local planning)
- **GitHub OIDC Provider**: For CI/CD authentication
- **KMS Keys** (optional): For enhanced state file encryption

## AWS Account Details

- **Account Name**: ca-primary
- **Region**: ca-central-1
- **Purpose**: Databricks workspace infrastructure and data pipeline management for Canadian region

## Prerequisites

Before running this bootstrap:

1. **AWS Access**: You need administrator access to the ca-primary account
   - Configure SSO: `aws sso login --profile ca-primary-sso-administrator-access`

2. **Terraform/OpenTofu**: Version 1.0 or higher installed locally

3. **GitHub Repository Access**: For OIDC provider configuration

## Initial Setup

### 1. Configure Variables

The `terraform.tfvars` file is pre-configured with sensible defaults:

```hcl
aws_profile = "ca-primary-sso-administrator-access"
aws_region  = "ca-central-1"
project_name = "hermes"
environment  = "ca-primary"
```

Review and modify if needed for your specific use case.

### 2. Initialize and Apply

```bash
# Navigate to this directory
cd terraform/bootstrap/ca-primary

# Initialize Terraform (this uses local state)
tofu init

# Review the plan
tofu plan

# Apply the bootstrap configuration
tofu apply
```

### 3. Important Outputs

After successful apply, note these outputs:

- `spacelift_deploy_role_arn`: Use this ARN in Spacelift stack AWS integrations
- `terraform_state_bucket_id`: Use this bucket name in backend configurations
- `github_actions_role_arn`: Use this for GitHub Actions AWS authentication

## Backend Configuration

After bootstrapping, configure the backend for other Terraform/Terragrunt configurations:

```hcl
terraform {
  backend "s3" {
    bucket = "hermes-ca-primary-terraform-state"
    key    = "path/to/your/terraform.tfstate"
    region = "ca-central-1"
  }
}
```

## Resources Created

### S3 Bucket
- **Name**: `hermes-ca-primary-terraform-state`
- **Versioning**: Enabled
- **Encryption**: AES256 (KMS optional)
- **Public Access**: Blocked
- **Lifecycle**: Cleans up old versions after 90 days

### IAM Roles

#### Spacelift Deploy Role
- **Name**: `hermes-ca-primary-spacelift-deploy`
- **Purpose**: Used by Spacelift for infrastructure deployment
- **Trust**: Spacelift account (324880187172)
- **Permissions**: Custom policy with deployment permissions (or AdministratorAccess if enabled)

### GitHub OIDC Provider
- Enables GitHub Actions to authenticate to AWS without static credentials
- Scoped to CrisisTextLine/alchemy repository
- Read access to Databricks Secrets Manager secrets

## Security Considerations

1. **State File**: Contains sensitive data - S3 bucket has versioning and encryption enabled
2. **IAM Roles**: Limited to specific trust relationships and purposes
3. **OIDC**: Preferred over static credentials for CI/CD
4. **KMS**: Optional but recommended for enhanced security in production

## Maintenance

### Updating the Bootstrap

```bash
# Pull latest changes
git pull

# Plan to see what will change
tofu plan

# Apply updates
tofu apply
```

### Destroying (Use with Extreme Caution!)

```bash
# This will destroy ALL bootstrap infrastructure
# Only do this if you're absolutely sure
tofu destroy
```

**Warning**: Destroying the bootstrap will make it impossible to manage existing infrastructure in this account via Terraform!

## Troubleshooting

### Authentication Issues
```bash
# Verify AWS credentials
aws sts get-caller-identity --profile ca-primary-sso-administrator-access

# Re-login if expired
aws sso login --profile ca-primary-sso-administrator-access
```

### S3 Bucket Already Exists
If the bucket name is already taken, set a custom name in `terraform.tfvars`:
```hcl
s3_bucket_name = "your-unique-bucket-name"
```

### IAM Permission Errors
Ensure your AWS user/role has Administrator access in the ca-primary account.

## Related Documentation

- [Spacelift Documentation](../../spacelift/)
- [AWS Account Setup](../../../docs/)
- [Databricks Bootstrap Guide](../ctl-databricks/README.md)

## Support

For issues or questions:
- **Team**: Data Engineering
- **Slack**: #data-engineering
- **Docs**: Confluence - Hermes Infrastructure

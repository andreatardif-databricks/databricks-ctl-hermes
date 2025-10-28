# Bootstrap Infrastructure for CTL Databricks Account

This directory contains the bootstrap Terraform configuration for the `ctl-databricks` AWS account. This infrastructure must be created **before** any other resources in this account.

## Overview

The bootstrap configuration creates the foundational infrastructure needed for managing Terraform state and deploying resources to the ctl-databricks account, including:

- **S3 Bucket**: Secure storage for Terraform state files
- **IAM Roles**: 
  - Spacelift deployment role (full permissions for infrastructure deployment)
  - Developer read-only role (for local planning)
- **GitHub OIDC Provider**: For CI/CD authentication
- **KMS Keys** (optional): For enhanced state file encryption

## AWS Account Details

- **Account Name**: ctl-databricks
- **Account ID**: `135624721198`
- **Region**: us-east-1
- **Purpose**: Databricks workspace infrastructure and data pipeline management

## Prerequisites

Before running this bootstrap:

1. **AWS Access**: You need administrator access to the ctl-databricks account
   - Configure SSO: `aws sso login --profile ctl-databricks-sso-administrator-access`

2. **Terraform/OpenTofu**: Version 1.0 or higher installed locally

3. **GitHub Repository Access**: For OIDC provider configuration

## Initial Setup

### 1. Configure Variables

The `terraform.tfvars` file is pre-configured with sensible defaults:

```hcl
aws_profile = "ctl-databricks-sso-administrator-access"
aws_region  = "us-east-1"
project_name = "hermes"
environment  = "ctl-databricks"
```

Review and modify if needed for your specific use case.

### 2. Initialize and Apply

```bash
# Navigate to this directory
cd terraform/bootstrap/ctl-databricks

# Initialize Terraform (this uses local state for bootstrap)
terraform init

# Review the plan
terraform plan

# Apply the configuration
terraform apply
```

### 3. Verify Outputs

After successful apply, you'll see outputs including:

```
spacelift_deploy_role_arn = "arn:aws:iam::135624721198:role/hermes-ctl-databricks-spacelift-deploy"
developer_readonly_role_arn = "arn:aws:iam::135624721198:role/hermes-ctl-databricks-developer-readonly"
terraform_state_bucket_id = "hermes-ctl-databricks-terraform-state"
```

Save these values - they're needed for downstream configurations.

## What Gets Created

### 1. S3 State Bucket
**Name**: `hermes-ctl-databricks-terraform-state`

**Features**:
- Versioning disabled (enabled in production environments)
- AES256 encryption at rest
- Public access completely blocked
- Lifecycle rules for cleanup (90-day retention)

**Purpose**: Stores Terraform state files for all infrastructure in this account.

### 2. Spacelift Deployment Role
**Name**: `hermes-ctl-databricks-spacelift-deploy`

**Trust Policy**: Can be assumed by Spacelift's AWS account with appropriate external ID

**Permissions**: Custom policy with deployment permissions including:
- S3 (full access)
- EC2, ECS, ECR (full access)
- Lambda (full access)
- IAM (limited - create/modify roles and policies, but cannot create users)
- RDS, CloudWatch Logs, Secrets Manager, SSM
- Route53, Application Load Balancer

**Security**: Explicitly denies dangerous IAM actions (creating users, access keys)

### 3. Developer Read-Only Role
**Name**: `hermes-ctl-databricks-developer-readonly`

**Purpose**: Allows developers to run `terraform plan` locally with real state

**Trust Policy**: Can be assumed by any SSO user in the account

**Permissions**:
- Read Terraform state from S3
- All AWS read-only operations (Describe*, Get*, List*)
- Cannot modify any resources

**Usage**:
```bash
# Add to ~/.aws/config
[profile hermes-ctl-databricks-developer]
role_arn = arn:aws:iam::135624721198:role/hermes-ctl-databricks-developer-readonly
source_profile = ctl-databricks-sso-administrator-access
region = us-east-1

# Use for local planning
export AWS_PROFILE=hermes-ctl-databricks-developer
terraform plan
```

### 4. GitHub Actions OIDC Provider (Optional)
**Purpose**: Enables GitHub Actions to authenticate to AWS without long-lived credentials

**Configuration**: 
- Org: `CrisisTextLine`
- Repo: `hermes`

**Permissions**: ECR and Lambda update permissions for CI/CD workflows

## State Management

⚠️ **Important**: This bootstrap configuration uses **local state** stored in this directory.

**Why Local State?**
- Chicken-and-egg problem: We can't store state in S3 before the bucket exists
- This is intentional and follows Terraform best practices for bootstrap

**State File Location**: `terraform.tfstate` in this directory

**Backup Strategy**:
- Commit the state file to version control (it contains no secrets)
- Or store it in a separate, pre-existing S3 bucket if your organization requires it

## Configuration Options

### S3 Versioning
```hcl
enable_s3_versioning = false  # Set to true for production
```

### KMS Encryption
```hcl
enable_kms_encryption = false  # Set to true for enhanced security
```

### Admin Policy (Simpler but Less Secure)
```hcl
use_admin_policy = true  # Gives AdministratorAccess to Spacelift role
```

### Lifecycle Rules
```hcl
s3_lifecycle_rules = [
  {
    id                                     = "cleanup_old_state_versions"
    enabled                                = true
    noncurrent_version_expiration_days     = 90
    abort_incomplete_multipart_upload_days = 7
  }
]
```

## Next Steps

After bootstrap is complete:

### 1. Create Spacelift Stack
Navigate to `terraform/spacelift/ctl-databricks/wakanda/` and follow the README to create the Spacelift stack for deploying wakanda infrastructure.

### 2. Configure Backend for Other Modules
Any other Terraform modules in this account should use the created S3 bucket:

```hcl
terraform {
  backend "s3" {
    bucket = "hermes-ctl-databricks-terraform-state"
    key    = "path/to/your/module/terraform.tfstate"
    region = "us-east-1"
  }
}
```

### 3. Store Spacelift Credentials
If you haven't already, store Spacelift API credentials in AWS Secrets Manager:

```bash
aws secretsmanager create-secret \
  --name spacelift-data-eng-api-keys \
  --description "Spacelift API credentials for Data Engineering team" \
  --secret-string '{"SPACELIFT_API_KEY_ID":"your-key-id","SPACELIFT_API_KEY_SECRET":"your-secret"}' \
  --profile ctl-databricks-sso-administrator-access
```

## Maintenance

### Updating the Bootstrap
```bash
terraform plan
terraform apply
```

### Destroying the Bootstrap
⚠️ **WARNING**: This will destroy all bootstrap resources including the state bucket!

```bash
# Only do this if you're sure!
terraform destroy
```

**Before destroying**:
- Ensure all other resources in the account are destroyed
- Ensure the state bucket is empty (set `s3_force_destroy = true` if needed)
- Back up any important state files

### Rotating IAM Roles
The IAM roles created here are foundational. If you need to rotate:
1. Create new roles with different names
2. Update all references to the old role ARN
3. Delete old roles once confirmed unused

## Security Best Practices

1. **Least Privilege**: The Spacelift role uses a custom policy, not AdministratorAccess
2. **No User Access**: IAM user creation is explicitly denied
3. **State Encryption**: S3 bucket is encrypted at rest
4. **Private Bucket**: All public access is blocked
5. **Read-Only Local Access**: Developers have read-only access for planning

## Troubleshooting

### "Bucket already exists" Error
The S3 bucket name is globally unique. If it exists, either:
- Import the existing bucket: `terraform import aws_s3_bucket.terraform_state <bucket-name>`
- Choose a different bucket name in `terraform.tfvars`

### "Access Denied" Error
Ensure your AWS profile has administrator access:
```bash
aws sts get-caller-identity --profile ctl-databricks-sso-administrator-access
```

### GitHub OIDC Provider Issues
If you don't need GitHub Actions integration:
```hcl
create_github_oidc_provider = false
```

## Related Documentation

- [Spacelift Stack README](../../spacelift/ctl-databricks/wakanda/README.md)
- [Wakanda Repository](https://github.com/CrisisTextLine/wakanda)
- [AWS Bootstrap Best Practices](https://docs.aws.amazon.com/prescriptive-guidance/latest/terraform-aws-provider-best-practices/state-management.html)

## Support

For questions or issues:
- Data Engineering Team: `#data-engineering` Slack channel
- Infrastructure Team: `#infrastructure` Slack channel
- AWS Access Issues: Contact your AWS administrator

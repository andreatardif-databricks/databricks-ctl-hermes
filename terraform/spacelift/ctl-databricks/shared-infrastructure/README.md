# Spacelift Stack - ctl-databricks/shared-infrastructure

This directory contains the Spacelift stack configuration for managing the `terraform/accounts/ctl-databricks/shared-infrastructure` environment.

## Overview

This Spacelift stack:
- **Tracks**: `terraform/accounts/ctl-databricks/shared-infrastructure` directory in the hermes repository
- **AWS Account**: ctl-databricks (135624721198)
- **IAM Role**: `hermes-ctl-databricks-spacelift-deploy` (created by bootstrap)
- **Branch**: main
- **Terraform Version**: 1.10.6 (OpenTofu)

## Prerequisites

Before deploying this stack, ensure:

1. **Bootstrap completed**: The IAM role must exist in the ctl-databricks account
   - Location: `terraform/bootstrap/ctl-databricks/spacelift.tf`
   - Role ARN: `arn:aws:iam::135624721198:role/hermes-ctl-databricks-spacelift-deploy`

2. **Spacelift credentials**: Set environment variables
   ```bash
   export SPACELIFT_API_KEY_ID=$(aws secretsmanager get-secret-value \
     --secret-id spacelift-data-eng-api-keys \
     --query SecretString --output text | jq -r .SPACELIFT_API_KEY_ID)
   export SPACELIFT_API_KEY_SECRET=$(aws secretsmanager get-secret-value \
     --secret-id spacelift-data-eng-api-keys \
     --query SecretString --output text | jq -r .SPACELIFT_API_KEY_SECRET)
   ```

3. **AWS authentication**: Configure SSO for ctl-databricks account
   ```bash
   aws sso login --profile ctl-databricks-sso-administrator-access
   ```

## Deployment Steps

### 1. Initialize Terraform

```bash
cd terraform/spacelift/ctl-databricks/shared-infrastructure
terraform init
```

### 2. Review the Plan

```bash
terraform plan
```

This will show:
- Spacelift stack creation
- AWS integration setup
- Integration attachment to stack

### 3. Apply the Configuration

```bash
terraform apply
```

### 4. Verify in Spacelift UI

After applying, visit:
- https://crisistextline.app.spacelift.io
- Navigate to the DataEng space
- Find the stack: `hermes-ctl-databricks-shared-infrastructure`

## Configuration

### Key Variables (terraform.tfvars)

- **stack_name**: `hermes-ctl-databricks-shared-infrastructure`
- **project_root**: `terraform/accounts/ctl-databricks/shared-infrastructure`
- **aws_role_arn**: `arn:aws:iam::135624721198:role/hermes-ctl-databricks-spacelift-deploy`
- **autodeploy**: `false` (manual approval required)
- **worker_pool_id**: `01JK9J498KJQXQ3S4QWQ0TJ1GV`

### Backend Configuration

State is stored in:
- **Bucket**: `hermes-ctl-databricks-terraform-state`
- **Key**: `spacelift/ctl-databricks/shared-infrastructure/terraform.tfstate`
- **Region**: us-east-1

## Stack Behavior

### Two-Run Requirement for IAM Role Self-Assuming

The `uc_service_credential_secrets` IAM role requires **two separate Terraform applies** to avoid circular dependency:

1. **First Run** (`first_run = true`):
   - Creates the IAM role with only the Unity Catalog Master Role in trust policy
   - Avoids the circular dependency where role references itself before existing
   
2. **Second Run** (`first_run = false`):
   - Updates the trust policy to add self-assuming permission (required by Unity Catalog since Jan 2025)
   - Now safe because role exists and has a known ARN

#### How to Apply

**Initial Creation:**
```bash
# In terraform/accounts/ctl-databricks/shared-infrastructure/terraform.tfvars
first_run = true

# Apply in Spacelift or locally:
terraform apply
```

**After First Apply Succeeds:**
```bash
# Update terraform.tfvars:
first_run = false

# Apply again:
terraform apply
```

This pattern follows [Databricks Unity Catalog documentation](https://docs.databricks.com/data-governance/unity-catalog/get-started.html#cloud-tenant-setup-aws) and is also used in terraform-root-module's metastore module.

### Autodeploy
Currently set to `false`. Changes to the tracked directory will:
1. Trigger a Spacelift run
2. Show a plan
3. **Wait for manual approval** before applying

To enable autodeploy, set `autodeploy = true` in `terraform.tfvars` and re-apply.

### Worker Pool
Uses the dedicated worker pool (`01JK9J498KJQXQ3S4QWQ0TJ1GV`) for:
- Faster execution
- Private network access if needed
- Consistent environment

## Troubleshooting

### "Failed to assume role"
- Verify the IAM role exists in the ctl-databricks account
- Check the trust policy allows Spacelift (324880187172)
- Verify external ID matches: `CrisisTextLine@*`

### "Backend initialization failed"
- Ensure S3 bucket exists: `hermes-ctl-databricks-terraform-state`
- Verify you have access to the ctl-databricks account
- Check AWS credentials are configured

### "Spacelift API authentication failed"
- Verify environment variables are set
- Check credentials in AWS Secrets Manager
- Ensure you have the correct API endpoint

## Outputs

After successful apply, outputs include:
- `stack_id`: Spacelift stack ID
- `stack_name`: Stack name in Spacelift
- `stack_url`: Direct URL to stack in Spacelift UI
- `aws_integration_id`: ID of the AWS integration
- `dataeng_space_id`: DataEng space ID

## Related Documentation

- Bootstrap: `terraform/bootstrap/ctl-databricks/`
- Tracked directory: `terraform/accounts/ctl-databricks/shared-infrastructure/`
- Spacelift UI: https://crisistextline.app.spacelift.io

## Maintenance

### Updating the Stack
To update stack configuration:
1. Modify variables in `terraform.tfvars`
2. Run `terraform plan` to review changes
3. Run `terraform apply` to update the stack

### Destroying the Stack
```bash
terraform destroy
```

**Warning**: This removes the Spacelift stack but does NOT destroy resources managed by the stack. Those must be destroyed separately through the stack's Terraform workspace.

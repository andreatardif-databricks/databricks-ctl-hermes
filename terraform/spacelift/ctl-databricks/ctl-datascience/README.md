# Spacelift Stack - ctl-databricks/ctl-datascience

This directory contains the Spacelift stack configuration for managing the `terraform/accounts/ctl-databricks/ctl-datascience` environment.

## Overview

This Spacelift stack:
- **Tracks**: `terraform/accounts/ctl-databricks/ctl-datascience` directory in the hermes repository
- **AWS Account**: ctl-databricks (135624721198)
- **IAM Role**: `hermes-ctl-databricks-spacelift-deploy` (created by bootstrap)
- **Branch**: main
- **Terraform Version**: 1.10.6 (OpenTofu)
- **Purpose**: Manage Data Science workspace-level resources (S3 buckets for Research & Impact backups)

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
cd terraform/spacelift/ctl-databricks/ctl-datascience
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
- Find the stack: `hermes-ctl-databricks-ctl-datascience`

### 5. Trigger Initial Run

After the stack is created, trigger a run in Spacelift to create the S3 bucket:
1. Go to the stack in Spacelift UI
2. Click "Trigger" to create a new run
3. Review the plan (should show creation of `ctl-databricks-research-impact-backup` S3 bucket)
4. Approve the run to create the resources

## Configuration

### Key Variables (terraform.tfvars)

- **stack_name**: `hermes-ctl-databricks-ctl-datascience`
- **project_root**: `terraform/accounts/ctl-databricks/ctl-datascience`
- **aws_role_arn**: `arn:aws:iam::135624721198:role/hermes-ctl-databricks-spacelift-deploy`
- **autodeploy**: `true` (automatic deployment enabled)
- **worker_pool_id**: `01JK9J498KJQXQ3S4QWQ0TJ1GV`

### Backend Configuration

State is stored in:
- **Bucket**: `hermes-ctl-databricks-terraform-state`
- **Key**: `spacelift/ctl-databricks/ctl-datascience/terraform.tfstate`
- **Region**: us-east-1

## Stack Behavior

### Autodeploy
Currently set to `true`. Changes to the tracked directory will:
1. Trigger a Spacelift run automatically
2. Show a plan
3. **Automatically apply** if the plan is successful

To disable autodeploy, set `autodeploy = false` in `terraform.tfvars` and re-apply.

### Worker Pool
Uses the dedicated worker pool (`01JK9J498KJQXQ3S4QWQ0TJ1GV`) for:
- Faster execution
- Private network access if needed
- Consistent environment

## Resources Managed

This stack manages:
- **S3 Bucket**: `ctl-databricks-research-impact-backup`
  - Weekly backups of Research & Impact Databricks workspace
  - Versioning enabled
  - Lifecycle: 90 days → Glacier, 365 days → deletion
  - HTTPS-only access enforced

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
- Tracked directory: `terraform/accounts/ctl-databricks/ctl-datascience/`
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

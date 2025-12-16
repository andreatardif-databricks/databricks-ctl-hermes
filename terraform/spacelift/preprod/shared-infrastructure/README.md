# Spacelift Stack - preprod/shared-infrastructure

This directory contains the Spacelift stack configuration for managing the `terraform/accounts/preprod/shared-infrastructure` environment.

## Overview

This Spacelift stack:
- **Tracks**: `terraform/accounts/preprod/shared-infrastructure` directory in the hermes repository
- **AWS Account**: preprod (533267194638)
- **IAM Role**: `hermes-preprod-spacelift-deploy` (created by bootstrap)
- **Branch**: main
- **Terraform Version**: 1.10.6 (OpenTofu)

## Prerequisites

Before deploying this stack, ensure:

1. **Bootstrap completed**: The IAM role must exist in the preprod account
   - Location: `terraform/bootstrap/preprod/spacelift.tf`
   - Role ARN: `arn:aws:iam::533267194638:role/hermes-preprod-spacelift-deploy`

2. **Spacelift credentials**: Set environment variables
   ```bash
   export SPACELIFT_API_KEY_ID=$(aws secretsmanager get-secret-value \
     --secret-id spacelift-data-eng-api-keys \
     --query SecretString --output text | jq -r .SPACELIFT_API_KEY_ID)
   export SPACELIFT_API_KEY_SECRET=$(aws secretsmanager get-secret-value \
     --secret-id spacelift-data-eng-api-keys \
     --query SecretString --output text | jq -r .SPACELIFT_API_KEY_SECRET)
   ```

3. **AWS authentication**: Configure SSO for preprod account
   ```bash
   aws sso login --profile preprod-sso-administrator-access
   ```

## Deployment Steps

### 1. Initialize Terraform

```bash
cd terraform/spacelift/preprod/shared-infrastructure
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
- Find the stack: `hermes-preprod-shared-infrastructure`

## Configuration

### Key Variables (terraform.tfvars)

- **stack_name**: `hermes-preprod-shared-infrastructure`
- **project_root**: `terraform/accounts/preprod/shared-infrastructure`
- **aws_role_arn**: `arn:aws:iam::533267194638:role/hermes-preprod-spacelift-deploy`
- **autodeploy**: `false` (manual approval required)
- **worker_pool_id**: `01JK9J498KJQXQ3S4QWQ0TJ1GV`

### Backend Configuration

State is stored in:
- **Bucket**: `hermes-preprod-terraform-state`
- **Key**: `spacelift/preprod/shared-infrastructure/terraform.tfstate`
- **Region**: us-east-1

## Stack Behavior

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
- Consistent execution environment

## Stack Management

### Triggering a Run
Pushes to the tracked `project_root` directory or `terraform/modules/**` will automatically trigger a run.

### Manual Runs
You can trigger runs manually from the Spacelift UI:
1. Navigate to the stack
2. Click "Trigger Run"
3. Select run type (plan/apply)

### Viewing Logs
All run logs are available in the Spacelift UI under the "Runs" tab.

## Troubleshooting

### Authentication Issues
If you see authentication errors:
1. Verify environment variables are set correctly
2. Check that the IAM role exists and has correct trust policy
3. Confirm Spacelift can assume the role

### State Lock Issues
If the state is locked:
1. Check if another run is in progress
2. Force unlock if necessary (use with caution)

## Support

For questions or issues, contact the Data Engineering team or refer to the Hermes documentation.

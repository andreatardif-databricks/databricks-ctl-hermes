## Spacelift Stack - ctl-databricks/ctl-prod

This directory contains the Spacelift stack configuration for managing the `terraform/accounts/ctl-databricks/ctl-prod` environment.

### Overview

This Spacelift stack:
- **Tracks**: `terraform/accounts/ctl-databricks/ctl-prod` directory in the hermes repository
- **AWS Account**: ctl-databricks (135624721198)
- **IAM Role**: `hermes-ctl-databricks-spacelift-deploy` (created by bootstrap)
- **Branch**: main
- **Terraform Version**: 1.10.6 (OpenTofu)

### Prerequisites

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

### Deployment Steps

1. Initialize Terraform
   ```bash
   cd terraform/spacelift/ctl-databricks/ctl-prod
   terraform init
   ```

2. Review the Plan
   ```bash
   terraform plan
   ```

3. Apply the Configuration
   ```bash
   terraform apply
   ```

4. Verify in Spacelift UI
   - https://crisistextline.app.spacelift.io
   - Navigate to the DataEng space
   - Find the stack: `hermes-ctl-databricks-ctl-prod`

### Configuration

- **stack_name**: `hermes-ctl-databricks-ctl-prod`
- **project_root**: `terraform/accounts/ctl-databricks/ctl-prod`
- **aws_role_arn**: `arn:aws:iam::135624721198:role/hermes-ctl-databricks-spacelift-deploy`
- **autodeploy**: `true` (auto-apply on merge)
- **worker_pool_id**: `01JK9J498KJQXQ3S4QWQ0TJ1GV`

### Backend Configuration

State is stored in:
- **Bucket**: `hermes-ctl-databricks-terraform-state`
- **Key**: `spacelift/ctl-databricks/ctl-prod/terraform.tfstate`
- **Region**: us-east-1

### Stack Behavior

#### Autodeploy
Enabled. Changes to the tracked directory will:
1. Trigger a Spacelift run
2. Show a plan
3. Apply automatically after checks (per stack policy)

#### Worker Pool
Uses the dedicated worker pool (`01JK9J498KJQXQ3S4QWQ0TJ1GV`).

### Outputs

After successful apply, outputs include:
- `stack_id`: Spacelift stack ID
- `stack_name`: Stack name in Spacelift
- `stack_url`: Direct URL to stack in Spacelift UI
- `aws_integration_id`: ID of the AWS integration

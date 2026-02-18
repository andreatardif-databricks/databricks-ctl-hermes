# Spacelift Stack - preprod/redpanda

This directory contains the Spacelift stack configuration for managing the `terraform/accounts/preprod/shared-infrastructure/redpanda` environment.

## Overview

This Spacelift stack:
- **Tracks**: `terraform/accounts/preprod/shared-infrastructure/redpanda` directory in the hermes repository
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
cd terraform/spacelift/preprod/redpanda
terraform init
```

### 2. Review the Plan

```bash
terraform plan
```

### 3. Apply the Configuration

```bash
terraform apply
```

### 4. Verify in Spacelift UI

After applying, visit:
- https://crisistextline.app.spacelift.io
- Navigate to the DataEng space
- Find the stack: `hermes-preprod-redpanda`

## Configuration

### Key Variables (terraform.tfvars)

- **stack_name**: `hermes-preprod-redpanda`
- **project_root**: `terraform/accounts/preprod/shared-infrastructure/redpanda`
- **aws_role_arn**: `arn:aws:iam::533267194638:role/hermes-preprod-spacelift-deploy`
- **autodeploy**: `false` (manual approval required)
- **worker_pool_id**: `01JK9J498KJQXQ3S4QWQ0TJ1GV`

### Backend Configuration

State is stored in:
- **Bucket**: `hermes-preprod-terraform-state`
- **Key**: `spacelift/preprod/redpanda/terraform.tfstate`
- **Region**: us-east-1

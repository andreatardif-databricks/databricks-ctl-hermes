# Spacelift Stack - ca-primary/shared-infrastructure

This directory contains the Spacelift stack configuration for managing the `terraform/accounts/ca-primary/shared-infrastructure` environment.

## Overview

This Spacelift stack:
- **Tracks**: `terraform/accounts/ca-primary/shared-infrastructure` directory in the hermes repository
- **AWS Account**: ca-primary (347084598518)
- **Region**: ca-central-1
- **IAM Role**: `hermes-ca-primary-spacelift-deploy` (created by bootstrap)
- **Branch**: main
- **Terraform Version**: 1.10.6 (OpenTofu)

## Prerequisites

Before deploying this stack, ensure:

1. **Bootstrap completed**: The IAM role must exist in the ca-primary account
   - Location: `terraform/bootstrap/ca-primary/spacelift.tf`
   - Role ARN: `arn:aws:iam::347084598518:role/hermes-ca-primary-spacelift-deploy`

2. **Spacelift credentials**: Set environment variables
   ```bash
   export SPACELIFT_API_KEY_ID=$(aws secretsmanager get-secret-value \
     --secret-id spacelift-data-eng-api-keys \
     --query SecretString --output text | jq -r .SPACELIFT_API_KEY_ID)
   export SPACELIFT_API_KEY_SECRET=$(aws secretsmanager get-secret-value \
     --secret-id spacelift-data-eng-api-keys \
     --query SecretString --output text | jq -r .SPACELIFT_API_KEY_SECRET)
   ```

3. **AWS authentication**: Configure SSO for ca-primary account
   ```bash
   aws sso login --profile ca-primary-sso-administrator-access
   ```

## Deployment Steps

### 1. Initialize Terraform

```bash
cd terraform/spacelift/ca-primary/shared-infrastructure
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
- Find the stack: `hermes-ca-primary-shared-infrastructure`

## Configuration

### Key Variables (terraform.tfvars)

- **stack_name**: `hermes-ca-primary-shared-infrastructure`
- **project_root**: `terraform/accounts/ca-primary/shared-infrastructure`
- **aws_role_arn**: `arn:aws:iam::347084598518:role/hermes-ca-primary-spacelift-deploy`
- **autodeploy**: `true` (automatic deployment enabled)
- **worker_pool_id**: `01JK9J498KJQXQ3S4QWQ0TJ1GV`

### Backend Configuration

State is stored in:
- **Bucket**: `hermes-ca-primary-terraform-state`
- **Key**: `spacelift/ca-primary/shared-infrastructure/terraform.tfstate`
- **Region**: ca-central-1

## Stack Behavior

### Autodeploy
Currently set to `true`. Changes to the tracked directory will:
1. Trigger a Spacelift run
2. Show a plan
3. **Automatically apply** changes

To require manual approval, set `autodeploy = false` in `terraform.tfvars` and re-apply.

### Additional Project Globs
The stack also tracks changes to:
- `terraform/modules/**` - Shared Terraform modules

This means changes to shared modules will trigger runs for this stack as well.

### Worker Pool
Uses the dedicated worker pool (`01JK9J498KJQXQ3S4QWQ0TJ1GV`) for:
- Faster execution
- Private network access if needed
- Consistent build environment

## Outputs

After successful deployment, the following outputs are available:

- `stack_id`: Unique identifier for the Spacelift stack
- `stack_name`: Human-readable name of the stack
- `stack_url`: Direct link to stack in Spacelift UI
- `aws_integration_id`: ID of the AWS integration
- `dataeng_space_id`: ID of the DataEng Spacelift space

## Maintenance

### Updating Stack Configuration

To update the stack configuration:

1. Modify `terraform.tfvars` or other `.tf` files
2. Run `terraform plan` to review changes
3. Run `terraform apply` to update the Spacelift stack

Changes take effect immediately in Spacelift.

### Destroying the Stack

⚠️ **Warning**: Only destroy if you're certain this stack is no longer needed.

```bash
terraform destroy
```

This will:
- Remove the stack from Spacelift
- Remove AWS integration
- **Not** affect the actual infrastructure managed by the stack

## Troubleshooting

### Authentication Issues
```bash
# Verify Spacelift credentials
echo $SPACELIFT_API_KEY_ID

# Verify AWS credentials
aws sts get-caller-identity --profile ca-primary-sso-administrator-access
```

### Backend State Issues
If the backend bucket doesn't exist, run the bootstrap first:
```bash
cd terraform/bootstrap/ca-primary
terraform apply
```

### Stack Not Appearing in Spacelift
- Check that the space_id is correct: `hermes-01K70EXQZMX84E859QSVVS2TFW`
- Verify you have access to the DataEng space in Spacelift
- Check Spacelift API key permissions

## Related Documentation

- [Bootstrap Documentation](../../../bootstrap/ca-primary/README.md)
- [Spacelift Documentation](https://docs.spacelift.io/)
- [ctl-databricks Shared Infrastructure](../../ctl-databricks/shared-infrastructure/README.md)

## Support

For issues or questions:
- **Team**: Data Engineering
- **Slack**: #data-engineering
- **Docs**: Confluence - Hermes Infrastructure

# Spacelift Stack - innovation-sandbox/shared-infrastructure

This directory contains the Spacelift stack configuration for managing the `terraform/accounts/innovation-sandbox/shared-infrastructure` environment.

## Overview

This Spacelift stack:
- **Tracks**: `terraform/accounts/innovation-sandbox/shared-infrastructure` directory in the hermes repository
- **AWS Account**: innovation-sandbox (092841053073)
- **Region**: us-east-1
- **IAM Role**: `hermes-innovation-sandbox-spacelift-deploy` (created by bootstrap)
- **Branch**: main
- **Terraform Version**: 1.10.6 (OpenTofu)

## Managed Resources

The shared-infrastructure stack manages account-level resources shared across workspaces:

| Resource | Purpose |
|----------|---------|
| VPC (10.190.0.0/16) | Network infrastructure for Databricks workspaces |
| Private Subnets (3x /19) | Cluster networking across 3 AZs |
| Public Subnets (3x /24) | NAT Gateway placement |
| NAT Gateway | Outbound internet access for clusters |
| Internet Gateway | Public subnet connectivity |
| VPC Endpoints | S3, STS, Secrets Manager, SSM, EC2 access |
| Security Groups | Network security rules |

The infrastructure is defined in `terraform/accounts/innovation-sandbox/shared-infrastructure/`.

## Prerequisites

Before deploying this stack, ensure:

1. **Bootstrap completed**: The IAM role must exist in the innovation-sandbox account
   - Location: `terraform/bootstrap/innovation-sandbox/spacelift.tf`
   - Role ARN: `arn:aws:iam::092841053073:role/hermes-innovation-sandbox-spacelift-deploy`

2. **Spacelift credentials**: Set environment variables
   ```bash
   export SPACELIFT_API_KEY_ID=$(aws secretsmanager get-secret-value \
     --secret-id spacelift-data-eng-api-keys \
     --query SecretString --output text | jq -r .SPACELIFT_API_KEY_ID)
   export SPACELIFT_API_KEY_SECRET=$(aws secretsmanager get-secret-value \
     --secret-id spacelift-data-eng-api-keys \
     --query SecretString --output text | jq -r .SPACELIFT_API_KEY_SECRET)
   ```

3. **AWS authentication**: Configure SSO for innovation-sandbox account
   ```bash
   aws sso login --profile innovation-sandbox
   ```

## Deployment Steps

### 1. Initialize Terraform

```bash
cd terraform/spacelift/innovation-sandbox/shared-infrastructure
tofu init
```

### 2. Review the Plan

```bash
tofu plan
```

This will show:
- Spacelift stack creation
- AWS integration setup
- Integration attachment to stack

### 3. Apply the Configuration

```bash
tofu apply
```

### 4. Verify in Spacelift UI

After applying, visit:
- https://crisistextline.app.spacelift.io
- Navigate to the DataEng space
- Find the stack: `hermes-innovation-sandbox-shared-infrastructure`

## Configuration

### Key Variables (terraform.tfvars)

- **stack_name**: `hermes-innovation-sandbox-shared-infrastructure`
- **project_root**: `terraform/accounts/innovation-sandbox/shared-infrastructure`
- **aws_role_arn**: `arn:aws:iam::092841053073:role/hermes-innovation-sandbox-spacelift-deploy`
- **autodeploy**: `false` (manual approval required initially)
- **worker_pool_id**: `01JK9J498KJQXQ3S4QWQ0TJ1GV`

### Backend Configuration

State is stored in:
- **Bucket**: `hermes-innovation-sandbox-terraform-state`
- **Key**: `spacelift/innovation-sandbox/shared-infrastructure/terraform.tfstate`
- **Region**: us-east-1

## Stack Behavior

### Autodeploy
Currently set to `false`. Changes to the tracked directory will:
1. Trigger a Spacelift run
2. Show a plan
3. **Wait for manual approval**

To enable automatic deployment, set `autodeploy = true` in `terraform.tfvars` and re-apply.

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
2. Run `tofu plan` to review changes
3. Run `tofu apply` to update the Spacelift stack

Changes take effect immediately in Spacelift.

### Destroying the Stack

Warning: Only destroy if you're certain this stack is no longer needed.

```bash
tofu destroy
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
aws sts get-caller-identity --profile innovation-sandbox
```

### Backend State Issues
If the backend bucket doesn't exist, run the bootstrap first:
```bash
cd terraform/bootstrap/innovation-sandbox
tofu apply
```

### Stack Not Appearing in Spacelift
- Check that the space_id is correct: `hermes-01K70EXQZMX84E859QSVVS2TFW`
- Verify you have access to the DataEng space in Spacelift
- Check Spacelift API key permissions

## Related Documentation

- [Bootstrap Documentation](../../../bootstrap/innovation-sandbox/README.md)
- [Spacelift Documentation](https://docs.spacelift.io/)
- [ca-primary Shared Infrastructure](../../ca-primary/shared-infrastructure/README.md)

## Support

For issues or questions:
- **Team**: Data Engineering
- **Slack**: #build-data-eng-internal

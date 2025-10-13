# Spacelift Stack for CTL Databricks - Wakanda

This directory contains Terraform configuration to create and manage the Spacelift stack for the `wakanda` data pipeline in the `ctl-databricks` environment.

## Prerequisites

1. **Spacelift API Credentials**: Stored in AWS Secrets Manager
   - Secret name: `spacelift-data-eng-api-keys`
   - Secret format (JSON):
     ```json
     {
       "SPACELIFT_API_KEY_ID": "your-key-id",
       "SPACELIFT_API_KEY_SECRET": "your-secret"
     }
     ```

2. **DataEng Space**: Ensure the `DataEng` space exists in your Spacelift organization

3. **AWS Bootstrap**: The bootstrap infrastructure in `terraform/bootstrap/ctl-databricks` must be created first

## Usage

### Initial Setup

1. Copy the example tfvars file:
   ```bash
   cd terraform/spacelift/ctl-databricks/wakanda
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Customize `terraform.tfvars` if needed (defaults should work for most cases)

3. Initialize and apply:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

### What Gets Created

- **Spacelift Stack**: Named `wakanda-ctl-databricks`
  - Tracks the `main` branch of `CrisisTextLine/wakanda`
  - Project root: `provisioning/workspaces/ctl-prod`
  - Assigned to `DataEng` space

- **AWS Integration**: Connects Spacelift to AWS
  - Assumes role: `arn:aws:iam::135624721198:role/hermes-ctl-databricks-spacelift-deploy`
  - This role was created by the bootstrap configuration in `terraform/bootstrap/ctl-databricks`

### Configuration Options

Edit `terraform.tfvars` to customize:

- `stack_name`: Name of the stack in Spacelift (default: `wakanda-ctl-databricks`)
- `branch`: Git branch to track (default: `main`)
- `project_root`: Path to Terragrunt modules (default: `provisioning/workspaces/ctl-prod`)
- `autodeploy`: Auto-deploy on push (default: `false`)
- `terraform_version`: Terraform/OpenTofu version to use (default: `1.10.6`)
- `worker_pool_id`: Use a private worker pool (optional)
- `labels`: Tags for organization
- `space_id`: Spacelift space ID

## About Wakanda

The `wakanda` repository manages Databricks workspace-level infrastructure including:

- **ETL Jobs**: Data pipeline jobs for various data sources (Salesforce, Twilio, Platform DB, etc.)
- **Service Principals**: Dedicated service principals for each job
- **SQL Warehouses**: Serverless compute for analytics
- **Unity Catalog**: Workspace catalogs and schemas
- **Instance Profiles**: AWS IAM roles for Databricks compute

The repository uses Terragrunt to manage multiple workspace environments with shared configurations.

## After Creation

Once the stack is created:

1. Visit the Spacelift UI to view your stack
2. The stack will use the IAM role created in the bootstrap
3. Trigger runs manually or enable `autodeploy` for automatic deployments
4. The stack will deploy Databricks resources to the `ctl-prod` workspace

## Bootstrap Prerequisites

Before creating this Spacelift stack, ensure the following bootstrap infrastructure exists:

### 1. AWS IAM Role
The Spacelift deployment role must be created first:

```bash
cd terraform/bootstrap/ctl-databricks
terraform init
terraform plan
terraform apply
```

This creates:
- **Spacelift Deploy Role**: `hermes-ctl-databricks-spacelift-deploy` with full deployment permissions
- **Developer Read-Only Role**: For local Terraform planning
- **S3 Bucket**: For Terraform state storage (`hermes-ctl-databricks-terraform-state`)
- **GitHub Actions OIDC**: For CI/CD integration

### 2. AWS Account
- Account ID: `135624721198`
- Account Name: `ctl-databricks`
- Region: `us-east-1`

### 3. Databricks Workspace
Ensure the Databricks workspace is provisioned via `terraform-root-modules`:
- Workspace must be created in the account-level Databricks infrastructure
- Workspace admin token must be stored in AWS Secrets Manager
- Unity Catalog metastore must be configured

## Stack Configuration Details

### Repository Structure
This stack deploys from the `wakanda` repository with the following structure:

```
wakanda/
├── provisioning/
│   ├── workspaces/
│   │   ├── ctl-prod/              # Target deployment directory
│   │   │   ├── terragrunt-shared-settings.hcl
│   │   │   ├── workspace-vars.yaml
│   │   │   ├── etl/               # ETL job configurations
│   │   │   ├── serving-endpoint/  # ML serving endpoints
│   │   │   └── ...
│   │   ├── ctl-dev/
│   │   ├── ctl-datascience/
│   │   └── ...
│   └── terraform/
│       ├── common/                 # Reusable Terraform modules
│       └── logicalgroups/          # Larger subsystem modules
```

### Terragrunt Configuration
The stack uses Terragrunt for:
- Split state management across resources
- Dependency management between modules
- Provider configuration with workspace admin tokens
- Multi-provider setups (admin and service principal contexts)

## Deployment Workflow

### Manual Deployment
1. Navigate to the Spacelift stack in the UI
2. Click "Trigger" to create a new run
3. Review the plan
4. Approve and apply changes

### Automatic Deployment (Optional)
Set `autodeploy = true` in `terraform.tfvars` to enable automatic deployments on push to the tracked branch.

### Local Development
For local development and planning:
1. Use the developer read-only role created by bootstrap
2. Configure AWS profile:
   ```bash
   # Add to ~/.aws/config
   [profile hermes-ctl-databricks-developer]
   role_arn = arn:aws:iam::135624721198:role/hermes-ctl-databricks-developer-readonly
   source_profile = ctl-databricks-sso-administrator-access
   region = us-east-1
   ```
3. Run Terragrunt locally:
   ```bash
   cd provisioning/workspaces/ctl-prod/<module>
   terragrunt plan
   ```

## Troubleshooting

### Common Issues

1. **IAM Role Not Found**
   - Ensure bootstrap has been applied in `terraform/bootstrap/ctl-databricks`
   - Verify role ARN matches in both bootstrap outputs and `terraform.tfvars`

2. **Spacelift API Authentication Fails**
   - Check that `spacelift-data-eng-api-keys` secret exists in AWS Secrets Manager
   - Verify environment variables are set correctly
   - Ensure API key has appropriate permissions in Spacelift

3. **State Bucket Not Found**
   - Verify S3 bucket was created during bootstrap
   - Check bucket name matches in backend configuration: `hermes-ctl-databricks-terraform-state`

4. **Space Not Found**
   - Verify the `space_id` in `terraform.tfvars` matches the actual Spacelift space ID
   - Check permissions to access the space

## Security Considerations

- **IAM Role**: Uses principle of least privilege with custom policies
- **Admin Access**: Only Spacelift can assume the deployment role
- **State Encryption**: S3 state bucket uses AES256 encryption
- **Secret Management**: API credentials stored in AWS Secrets Manager
- **Token Rotation**: Workspace admin tokens rotate every 30 days

## Future Workspaces

To create stacks for other Databricks workspaces:
1. Copy this directory structure to `terraform/spacelift/ctl-databricks/<workspace-name>/`
2. Update `project_root` to match the workspace directory in wakanda
3. Customize labels and stack name appropriately
4. Ensure the IAM role has appropriate permissions
5. Apply the configuration

Example for `ctl-dev` workspace:
```hcl
stack_name   = "wakanda-ctl-dev"
project_root = "provisioning/workspaces/ctl-dev"
labels       = ["wakanda", "ctl-dev", "databricks", "development"]
```

## Related Documentation

- [Hermes Bootstrap README](../../bootstrap/ctl-databricks/README.md) (if exists)
- [Wakanda Provisioning README](https://github.com/CrisisTextLine/wakanda/blob/main/provisioning/README.md)
- [Spacelift Documentation](https://docs.spacelift.io/)
- [Terragrunt Documentation](https://terragrunt.gruntwork.io/)

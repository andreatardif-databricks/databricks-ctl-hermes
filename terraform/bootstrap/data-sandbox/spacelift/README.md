# Spacelift Bootstrap for Data Sandbox

This directory contains Terraform configuration to create and manage the Spacelift stack for the `hermes-data-sandbox` environment.

## Prerequisites

1. **Spacelift API Credentials**: You need API credentials to authenticate with Spacelift
   - Create an API key in Spacelift UI: Settings → API Keys
   - Set environment variables:
     ```bash
     export SPACELIFT_API_KEY_ID="your-key-id"
     export SPACELIFT_API_KEY_SECRET="your-key-secret"
     ```

2. **DataEng Space**: Ensure the `DataEng` space exists in your Spacelift organization

## Usage

### Initial Setup

1. Copy the example tfvars file:
   ```bash
   cd terraform/bootstrap/data-sandbox/spacelift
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

- **Spacelift Stack**: Named `hermes-data-sandbox`
  - Tracks the `main` branch of `CrisisTextLine/hermes`
  - Project root: `terraform/accounts/data-sandbox`
  - Assigned to `DataEng` space

- **AWS Integration**: Connects Spacelift to AWS
  - Assumes role: `arn:aws:iam::851725615284:role/hermes-data-sandbox-terraform-deploy`
  - This role was created by the main bootstrap configuration

### Configuration Options

Edit `terraform.tfvars` to customize:

- `stack_name`: Name of the stack in Spacelift
- `branch`: Git branch to track (default: `main`)
- `autodeploy`: Auto-deploy on push (default: `false`)
- `terraform_version`: Terraform version to use
- `worker_pool_id`: Use a private worker pool (optional)
- `labels`: Tags for organization

## After Creation

Once the stack is created:

1. Visit the Spacelift UI to view your stack
2. The stack will use the IAM role created in the main bootstrap
3. Trigger runs manually or enable `autodeploy` for automatic deployments

## Future Accounts

To create stacks for other environments:
1. Copy this directory structure to `terraform/bootstrap/<new-account>/spacelift/`
2. Update the variables to match the new account
3. Ensure the corresponding IAM role exists in the new account

# Spacelift Stack for Data Sandbox

This directory contains Terraform configuration to create and manage the Spacelift stack for the `hermes-data-sandbox` environment.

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

3. **AWS Bootstrap**: The bootstrap infrastructure in `terraform/bootstrap/data-sandbox` must be created first

## Usage

### Initial Setup

1. Copy the example tfvars file:
   ```bash
   cd terraform/spacelift/data-sandbox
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
  - Assumes role: `arn:aws:iam::851725615284:role/hermes-data-sandbox-spacelift-deploy`
  - This role was created by the bootstrap configuration in `terraform/bootstrap/data-sandbox`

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
1. Copy this directory structure to `terraform/spacelift/<new-account>/`
2. Update the variables to match the new account
3. Ensure the corresponding IAM role exists in the new account
4. Create the Spacelift API credentials secret in the new account's Secrets Manager

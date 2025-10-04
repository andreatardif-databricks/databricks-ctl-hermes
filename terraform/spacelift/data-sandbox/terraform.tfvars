# Example terraform.tfvars file for Spacelift bootstrap
# Copy this to terraform.tfvars and customize as needed

stack_name        = "hermes-data-sandbox-dev"
stack_description = "Hermes data infrastructure for data-sandbox environment"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/data-sandbox"

autodeploy        = false # Set to true to enable auto-deployment
terraform_version = "1.5.7"

labels = ["hermes", "data-sandbox", "terraform"]

create_aws_integration = true
aws_role_arn           = "arn:aws:iam::851725615284:role/hermes-data-sandbox-spacelift-deploy"

# Optional: Use a private worker pool
# worker_pool_id = "01HXXXXXXXXXXXXXXXXXXXXXXX"
# Spacelift Stack Configuration for us-staging/shared-infrastructure
# This stack tracks the terraform/accounts/us-staging/shared-infrastructure directory

stack_name        = "hermes-us-staging-shared-infrastructure"
stack_description = "Hermes shared infrastructure for us-staging account (Terraform-managed stack)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/us-staging/shared-infrastructure"

autodeploy        = false # Set to true to enable auto-deployment after initial setup
terraform_version = "1.10.6"

labels = ["hermes", "us-staging", "shared-infrastructure", "github"]

create_aws_integration = true
# IAM role created by terraform/bootstrap/us-staging/spacelift.tf
aws_role_arn = "arn:aws:iam::092841053073:role/hermes-us-staging-spacelift-deploy"

# DataEng Spacelift space
space_id = "hermes-01K70EXQZMX84E859QSVVS2TFW"

# Worker pool
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

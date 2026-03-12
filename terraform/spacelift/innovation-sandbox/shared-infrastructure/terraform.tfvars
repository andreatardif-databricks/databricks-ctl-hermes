# Spacelift Stack Configuration for innovation-sandbox/shared-infrastructure
# This stack tracks the terraform/accounts/innovation-sandbox/shared-infrastructure directory

stack_name        = "hermes-innovation-sandbox-shared-infrastructure"
stack_description = "Hermes shared infrastructure for innovation-sandbox account (Terraform-managed stack)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/innovation-sandbox/shared-infrastructure"

autodeploy        = false # Set to true to enable auto-deployment after initial setup
terraform_version = "1.10.6"

labels = ["hermes", "innovation-sandbox", "shared-infrastructure", "github"]

create_aws_integration = true
# IAM role created by terraform/bootstrap/innovation-sandbox/spacelift.tf
aws_role_arn = "arn:aws:iam::092841053073:role/hermes-innovation-sandbox-spacelift-deploy"

# DataEng Spacelift space
space_id = "hermes-01K70EXQZMX84E859QSVVS2TFW"

# Worker pool
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

# Spacelift Stack Configuration for uk-primary/shared-infrastructure
# This stack tracks the terraform/accounts/uk-primary/shared-infrastructure directory

stack_name        = "hermes-uk-primary-shared-infrastructure"
stack_description = "Hermes shared infrastructure for uk-primary account (Terraform-managed stack)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/uk-primary/shared-infrastructure"

autodeploy        = true # Set to false to disable auto-deployment
terraform_version = "1.10.6"

labels = ["hermes", "uk-primary", "shared-infrastructure", "github"]

create_aws_integration = true
# IAM role created by terraform/bootstrap/uk-primary/spacelift.tf
aws_role_arn = "arn:aws:iam::115258851062:role/hermes-uk-primary-spacelift-deploy"

# DataEng Spacelift space
space_id = "hermes-01K70EXQZMX84E859QSVVS2TFW"

# Worker pool
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

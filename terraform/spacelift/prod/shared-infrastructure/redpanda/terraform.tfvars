# Spacelift Stack Configuration for prod/redpanda
# This stack tracks the terraform/accounts/prod/shared-infrastructure/redpanda directory

stack_name        = "hermes-prod-shared-infrastructure-redpanda"
stack_description = "Hermes Redpanda infrastructure for prod account (Terraform-managed stack)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/prod/shared-infrastructure/redpanda"

autodeploy        = false # Set to true to enable auto-deployment
terraform_version = "1.10.6"

labels = ["hermes", "prod", "redpanda", "github"]

create_aws_integration = true
# IAM role created by terraform/bootstrap/prod/spacelift.tf
aws_role_arn = "arn:aws:iam::471112657116:role/hermes-prod-spacelift-deploy"

# DataEng Spacelift space
space_id = "hermes-01K70EXQZMX84E859QSVVS2TFW"

# Worker pool
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

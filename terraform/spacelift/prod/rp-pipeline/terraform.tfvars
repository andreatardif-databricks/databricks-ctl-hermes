# Spacelift Stack Configuration for prod/rp-pipeline
# This stack tracks the terraform/accounts/prod/rp-pipeline directory

stack_name        = "hermes-prod-rp-pipeline"
stack_description = "Hermes rp-pipeline CDC pipeline for prod account (Terraform-managed stack)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/prod/rp-pipeline"

autodeploy        = false # Set to true to enable auto-deployment
terraform_version = "1.10.6"

labels = ["hermes", "prod", "rp-pipeline", "github"]

create_aws_integration = true
# IAM role created by terraform/bootstrap/prod/spacelift.tf
aws_role_arn = "arn:aws:iam::471112657116:role/hermes-prod-spacelift-deploy"

# DataEng Spacelift space
space_id = "hermes-01K70EXQZMX84E859QSVVS2TFW"

# Worker pool
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

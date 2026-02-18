# Spacelift Stack Configuration for preprod/redpanda
# This stack tracks the terraform/accounts/preprod/shared-infrastructure/redpanda directory

stack_name        = "hermes-preprod-shared-infrastructure-redpanda"
stack_description = "Hermes Redpanda infrastructure for preprod account (Terraform-managed stack)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/preprod/shared-infrastructure/redpanda"

autodeploy        = true # Set to true to enable auto-deployment
terraform_version = "1.10.6"

labels = ["hermes", "preprod", "redpanda", "github"]

create_aws_integration = true
# IAM role created by terraform/bootstrap/preprod/spacelift.tf
aws_role_arn = "arn:aws:iam::533267194638:role/hermes-preprod-spacelift-deploy"

# DataEng Spacelift space
space_id = "hermes-01K70EXQZMX84E859QSVVS2TFW"

# Worker pool
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

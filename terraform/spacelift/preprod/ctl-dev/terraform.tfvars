# Spacelift Stack Configuration for preprod/ctl-dev
# This stack tracks the terraform/accounts/preprod/dev directory

stack_name        = "hermes-preprod-ctl-dev"
stack_description = "Hermes ctl-dev CDC pipeline for preprod account (Terraform-managed stack)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/preprod/ctl-dev"

autodeploy        = true
terraform_version = "1.10.6"

labels = ["hermes", "preprod", "ctl-dev", "github"]

create_aws_integration = true
# IAM role created by terraform/bootstrap/preprod/spacelift.tf
aws_role_arn = "arn:aws:iam::533267194638:role/hermes-preprod-spacelift-deploy"

# DataEng Spacelift space
space_id = "hermes-01K70EXQZMX84E859QSVVS2TFW"

# Worker pool
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

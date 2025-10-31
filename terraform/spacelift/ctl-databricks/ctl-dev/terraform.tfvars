# Spacelift Stack Configuration for ctl-databricks/ctl-dev
# This stack tracks the terraform/accounts/ctl-databricks/ctl-dev directory

stack_name        = "hermes-ctl-databricks-ctl-dev"
stack_description = "Hermes infrastructure for ctl-databricks/ctl-dev environment (Terraform-managed stack)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/ctl-databricks/ctl-dev"

autodeploy        = true # Set to false to disable auto-deployment
terraform_version = "1.10.6"

labels = ["hermes", "ctl-databricks", "ctl-dev", "github"]

create_aws_integration = true
# IAM role created by terraform/bootstrap/ctl-databricks/spacelift.tf
aws_role_arn           = "arn:aws:iam::135624721198:role/hermes-ctl-databricks-spacelift-deploy"

# DataEng Spacelift space
space_id = "hermes-01K70EXQZMX84E859QSVVS2TFW"

# Worker pool
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

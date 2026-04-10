# Spacelift Stack Configuration for preprod/platform-db-dev-pipeline
# This stack tracks the terraform/accounts/preprod/platform-db-dev-pipeline directory

stack_name        = "hermes-preprod-platform-db-dev-pipeline"
stack_description = "Platform DB Dev MySQL CDC pipeline - message table CDC to S3 (DATA-2026)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/preprod/platform-db-dev-pipeline"

autodeploy        = false # Manual trigger -- pipeline starts in stopped state
terraform_version = "1.10.6"

labels = ["hermes", "preprod", "platform-db-dev-pipeline", "github"]

create_aws_integration = true
aws_role_arn           = "arn:aws:iam::533267194638:role/hermes-preprod-spacelift-deploy"

space_id       = "hermes-01K70EXQZMX84E859QSVVS2TFW"
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

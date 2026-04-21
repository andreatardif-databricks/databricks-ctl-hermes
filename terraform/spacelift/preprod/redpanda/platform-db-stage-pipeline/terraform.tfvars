# Spacelift Stack Configuration for preprod/platform-db-stage-pipeline
# This stack tracks the terraform/accounts/preprod/redpanda/platform-db-stage-pipeline directory

stack_name        = "hermes-preprod-platform-db-stage-pipeline"
stack_description = "PlatformDB MySQL CDC pipeline for stage (DATA-1907)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/preprod/redpanda/platform-db-stage-pipeline"

autodeploy        = false # Manual trigger -- pipeline starts in stopped state
terraform_version = "1.10.6"

labels = ["hermes", "preprod", "platform-db-stage-pipeline", "github"]

create_aws_integration = true
aws_role_arn           = "arn:aws:iam::533267194638:role/hermes-preprod-spacelift-deploy"

space_id       = "hermes-01K70EXQZMX84E859QSVVS2TFW"
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

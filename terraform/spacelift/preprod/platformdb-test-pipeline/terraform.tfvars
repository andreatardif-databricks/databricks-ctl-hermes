# Spacelift Stack Configuration for preprod/platformdb-test-pipeline
# This stack tracks the terraform/accounts/preprod/platformdb-test-pipeline directory

stack_name        = "hermes-preprod-platformdb-test-pipeline"
stack_description = "PlatformDB MySQL CDC pipeline for preprod (DATA-1907)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/preprod/platformdb-test-pipeline"

autodeploy        = false # Manual trigger -- pipeline starts in stopped state
terraform_version = "1.10.6"

labels = ["hermes", "preprod", "platformdb-test-pipeline", "github"]

create_aws_integration = true
aws_role_arn           = "arn:aws:iam::533267194638:role/hermes-preprod-spacelift-deploy"

space_id       = "hermes-01K70EXQZMX84E859QSVVS2TFW"
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

# Spacelift Stack Configuration for preprod/alchemer-rp-pipeline
# This stack tracks the terraform/accounts/preprod/alchemer-rp-pipeline directory

stack_name        = "hermes-preprod-alchemer-rp-pipeline"
stack_description = "Alchemer API to S3 ingestion pipeline for preprod"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/preprod/alchemer-rp-pipeline"

autodeploy        = false
terraform_version = "1.10.6"

labels = ["hermes", "preprod", "alchemer-rp-pipeline", "github"]

create_aws_integration = true
aws_role_arn           = "arn:aws:iam::533267194638:role/hermes-preprod-spacelift-deploy"

space_id       = "hermes-01K70EXQZMX84E859QSVVS2TFW"
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

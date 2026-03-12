stack_name        = "hermes-preprod-platformdb-test"
stack_description = "PlatformDB MySQL test environment in preprod (DATA-1873)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/preprod/platformdb-test"

autodeploy        = false # Manual trigger -- snapshot copy must happen between phase 1 and 2
terraform_version = "1.10.6"

labels = ["hermes", "preprod", "platformdb-test", "github"]

create_aws_integration = true
aws_role_arn           = "arn:aws:iam::533267194638:role/hermes-preprod-spacelift-deploy"

space_id       = "hermes-01K70EXQZMX84E859QSVVS2TFW"
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

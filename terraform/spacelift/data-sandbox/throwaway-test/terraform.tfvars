# Throwaway test stack - DELETE AFTER TESTING GHA WORKFLOW
# This stack exists only to verify the spacelift.yml GHA workflow works end-to-end.

stack_name        = "hermes-throwaway-test"
stack_description = "Throwaway stack for testing GHA spacelift workflow - safe to delete"

repository   = "hermes"
branch       = "main"
project_root = "terraform/spacelift/data-sandbox/throwaway-test"

autodeploy        = false
terraform_version = "1.10.6"

labels = ["hermes", "data-sandbox", "throwaway", "test"]

create_aws_integration = true
aws_role_arn           = "arn:aws:iam::851725615284:role/hermes-data-sandbox-spacelift-deploy"

space_id     = "hermes-01K70EXQZMX84E859QSVVS2TFW"
manage_state = false

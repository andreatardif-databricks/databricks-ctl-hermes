# Throwaway test stack - DELETE AFTER TESTING GHA WORKFLOW
# This stack points at a non-existent project root intentionally.
# It exists only to verify the spacelift.yml GHA workflow works end-to-end.

stack_name        = "hermes-throwaway-test"
stack_description = "Throwaway stack for testing GHA spacelift workflow - safe to delete"

repository   = "hermes"
branch       = "main"
project_root = "terraform/spacelift/us-staging/throwaway-test"

autodeploy        = false
terraform_version = "1.10.6"

labels = ["hermes", "us-staging", "throwaway", "test"]

create_aws_integration = true
aws_role_arn           = "arn:aws:iam::092841053073:role/hermes-us-staging-spacelift-deploy"

space_id     = "hermes-01K70EXQZMX84E859QSVVS2TFW"
manage_state = false

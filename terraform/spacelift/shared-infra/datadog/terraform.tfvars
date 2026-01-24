# Spacelift Stack Configuration for Datadog
# ==========================================

stack_name        = "hermes-datadog"
stack_description = "Datadog configuration - log indexes and RBAC roles (managed via hermes)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/datadog"

autodeploy        = false
terraform_version = "1.10.6"

labels = ["hermes", "datadog", "shared-infra"]

# Spacelift space and worker pool (same as other hermes stacks)
space_id       = "hermes-01K70EXQZMX84E859QSVVS2TFW"
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"

# AWS Integration for S3 state bucket access
# NOTE: This role needs to exist in the shared-infra account (905418297396)
# If it doesn't exist, either:
# 1. Create it via bootstrap terraform, or
# 2. Set create_aws_integration = false and use Spacelift-managed state
create_aws_integration = true
aws_role_arn           = "arn:aws:iam::905418297396:role/hermes-shared-infra-spacelift-deploy"

# Datadog credentials - DO NOT commit actual values
# Set these via environment variables or use a .tfvars.local file (gitignored)
# datadog_api_key = "..."  # Set via TF_VAR_datadog_api_key
# datadog_app_key = "..."  # Set via TF_VAR_datadog_app_key

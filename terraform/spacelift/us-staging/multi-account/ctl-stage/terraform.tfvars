# terraform/spacelift/us-staging/ctl-stage/terraform.tfvars

stack_name        = "hermes-us-staging-ctl-stage"
stack_description = "CTL-Stage Databricks workspace in us-staging account (cross-account architecture)"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/us-staging/ctl-stage"

autodeploy        = false
terraform_version = "1.10.6"

labels = [
  "hermes",
  "us-staging",
  "ctl-stage",
  "databricks",
  "terraform",
  "data-engineering"
]

# AWS integrations
# Only the us-staging integration is needed. Cross-account access to ctl-databricks
# is handled via assume_role in the terraform code (providers.tf).
create_aws_integration            = true
aws_role_arn                      = "arn:aws:iam::092841053073:role/hermes-us-staging-spacelift-deploy"
create_ctl_databricks_integration = false

# Spacelift configuration
space_id     = "hermes-01K70EXQZMX84E859QSVVS2TFW"
manage_state = false

# Stack dependency - get this from the shared-infrastructure stack output
# Run: tofu -chdir=terraform/spacelift/us-staging/shared-infrastructure output stack_id
shared_infrastructure_stack_id = "hermes-us-staging-shared-infrastructure"

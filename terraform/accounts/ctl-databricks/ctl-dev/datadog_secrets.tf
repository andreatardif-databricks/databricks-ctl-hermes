# ==============================================================================
# DATADOG SECRET SCOPE
# ==============================================================================
# Syncs Datadog API key from the existing AWS Secrets Manager secret (managed by
# terraform-root-modules essential module) to a Databricks secret scope.
#
# The essential module in TRM creates a Datadog API key secret that's already
# used by other ctl-databricks workspaces. We reference it via remote state.

# ==============================================================================
# REFERENCE ESSENTIAL MODULE STATE (from terraform-root-modules)
# ==============================================================================

data "terraform_remote_state" "essential" {
  backend = "s3"
  config = {
    bucket = "ctl-databricks-spacelift-state"
    key    = "shared/ctl-databricks/us-east-1/essential/terraform.tfstate"
    region = "us-east-1"
  }
}

# ==============================================================================
# DATADOG API KEY FROM ESSENTIAL MODULE
# ==============================================================================

data "aws_secretsmanager_secret" "datadog_api_key" {
  arn = data.terraform_remote_state.essential.outputs.datadog_api_key_secret_arn
}

data "aws_secretsmanager_secret_version" "datadog_api_key" {
  secret_id = data.aws_secretsmanager_secret.datadog_api_key.id
}

# ==============================================================================
# DATABRICKS SECRET SCOPE FOR DATADOG
# ==============================================================================

module "datadog_secret_scope" {
  source = "../../../modules/databricks/secret-scope"

  scope_name = "datadog"

  secrets = {
    "api-key" = data.aws_secretsmanager_secret_version.datadog_api_key.secret_string
  }

  # Grant read access to data engineering group
  acls = {
    (data.databricks_group.data_eng.display_name) = "READ"
  }
}

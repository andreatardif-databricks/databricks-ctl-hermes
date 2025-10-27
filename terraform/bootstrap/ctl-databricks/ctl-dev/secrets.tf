# Data source to read Databricks credentials from AWS Secrets Manager
# This replaces the need for environment variables or hardcoded values

data "aws_secretsmanager_secret" "databricks_config" {
  name = "databricks/workspace-tf-tokens/${var.workspace_id}-${data.aws_region.current.name}"
  # For ctl-dev: databricks/workspace-tf-tokens/ctl-dev-us-east-1
}

data "aws_secretsmanager_secret_version" "databricks_config" {
  secret_id = data.aws_secretsmanager_secret.databricks_config.id
}

# Local variables to parse the secret JSON
locals {
  databricks_credentials = jsondecode(data.aws_secretsmanager_secret_version.databricks_config.secret_string)
  databricks_host        = local.databricks_credentials.workspace_host
  databricks_token       = local.databricks_credentials.workspace_token
}

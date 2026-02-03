# Data source for Databricks configuration from AWS Secrets Manager

data "aws_secretsmanager_secret" "databricks_config" {
  name = "databricks/workspace-tf-tokens/${local.workspace_vars.workspace_name}"
  # For ctl-prod: databricks/workspace-tf-tokens/ctl-prod-us-east-1
}

data "aws_secretsmanager_secret_version" "databricks_config" {
  secret_id = data.aws_secretsmanager_secret.databricks_config.id
}

# Data groups
data "databricks_group" "data_eng" {
  display_name = "databricks-ctl-prod-us-east-1-data-eng"
}

data "databricks_group" "data_science" {
  display_name = "databricks-ctl-prod-us-east-1-data-science"
}

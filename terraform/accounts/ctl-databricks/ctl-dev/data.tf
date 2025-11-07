# Data source for Databricks configuration from AWS Secrets Manager

data "aws_secretsmanager_secret" "databricks_config" {
  name = "databricks/workspace-tf-tokens/${var.workspace_name}-${var.region}"
  # For ctl-dev: databricks/workspace-tf-tokens/ctl-dev-us-east-1
}

data "aws_secretsmanager_secret_version" "databricks_config" {
  secret_id = data.aws_secretsmanager_secret.databricks_config.id
}

data "databricks_group" "data_eng" {
  display_name = "databricks-ctl-dev-us-east-1-data-eng"
}

# Get the run_as service principal used in databricks.yml
data "databricks_service_principal" "run_as_sp" {
  display_name = "ctl-external-contractors-us-east-1-github-actions"
}
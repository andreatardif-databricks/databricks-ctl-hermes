# Data source for Databricks configuration from AWS Secrets Manager

data "aws_secretsmanager_secret" "databricks_config" {
  name = "databricks/workspace-tf-tokens/${var.workspace_name}-${var.region}"
  # For ctl-external-contractors-: databricks/workspace-tf-tokens/ctl-external-contractors--us-east-1
}

data "aws_secretsmanager_secret_version" "databricks_config" {
  secret_id = data.aws_secretsmanager_secret.databricks_config.id
}

data "databricks_group" "external_contractors" {
  display_name = "databricks-ctl-external-contractors-us-east-1-v4c"
}

# Get the run_as service principal used in databricks.yml
data "databricks_service_principal" "run_as_sp" {
  display_name = "ctl-external-contractors-us-east-1-github-actions"
}

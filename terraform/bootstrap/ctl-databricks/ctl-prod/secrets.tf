# Data source to read Databricks credentials from AWS Secrets Manager
# This secret contains workspace admin credentials used for bootstrap operations

data "aws_secretsmanager_secret" "databricks_config" {
  name = "databricks/workspace-tf-tokens/${var.workspace_name}-${data.aws_region.current.name}"
  # For ctl-prod: databricks/workspace-tf-tokens/ctl-prod-us-east-1
}

data "aws_secretsmanager_secret_version" "databricks_config" {
  secret_id = data.aws_secretsmanager_secret.databricks_config.id
}

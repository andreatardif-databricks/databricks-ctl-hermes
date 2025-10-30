# Data source for Databricks configuration from AWS Secrets Manager
data "aws_secretsmanager_secret_version" "databricks_config" {
  secret_id = "databricks/workspace-tf-tokens/ctl-dev-us-east-1"  # Adjust as needed
}

# Extract account token from the secret
locals {
  databricks_account_token = jsondecode(data.aws_secretsmanager_secret_version.databricks_config.secret_string).account_token
}
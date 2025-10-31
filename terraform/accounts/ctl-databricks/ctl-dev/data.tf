# Data source for Databricks configuration from AWS Secrets Manager
data "aws_secretsmanager_secret_version" "databricks_config" {
  secret_id = "databricks/workspace-tf-tokens/ctl-dev-us-east-1"  # Adjust as needed
}
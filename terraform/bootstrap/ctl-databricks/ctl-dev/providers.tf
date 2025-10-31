# Databricks Provider Configuration
# Credentials are automatically read from AWS Secrets Manager (secrets.tf)
provider "databricks" {
  host  = jsondecode(data.aws_secretsmanager_secret_version.databricks_config.secret_string).workspace_host
  token = jsondecode(data.aws_secretsmanager_secret_version.databricks_config.secret_string).workspace_token
}

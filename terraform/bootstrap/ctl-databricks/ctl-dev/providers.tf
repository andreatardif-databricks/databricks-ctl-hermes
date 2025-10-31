# Databricks Provider Configuration
# Credentials are automatically read from AWS Secrets Manager (secrets.tf)

provider "databricks" {
  host  = local.databricks_host
  token = local.databricks_token
}

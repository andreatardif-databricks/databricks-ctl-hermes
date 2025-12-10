# terraform/accounts/ctl-databricks/ctl-datascience/providers.tf

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = var.common_tags
  }
}

# Databricks provider for serving endpoint API access
# Note: This provider is only used when serving_endpoint_access is configured
# The host/token are read from AWS Secrets Manager
provider "databricks" {
  host  = length(var.serving_endpoint_access) > 0 ? jsondecode(data.aws_secretsmanager_secret_version.databricks_config[0].secret_string).workspace_host : null
  token = length(var.serving_endpoint_access) > 0 ? jsondecode(data.aws_secretsmanager_secret_version.databricks_config[0].secret_string).workspace_token : null
}

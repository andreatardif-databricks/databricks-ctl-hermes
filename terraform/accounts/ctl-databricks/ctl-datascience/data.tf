# terraform/accounts/ctl-databricks/ctl-datascience/data.tf

# ==============================================================================
# DATA SOURCES FOR SERVING ENDPOINT API ACCESS
# ==============================================================================

locals {
  # Check if any serving endpoint access is configured
  has_serving_endpoint_access = length(var.serving_endpoint_access) > 0
}

# Databricks configuration from AWS Secrets Manager
data "aws_secretsmanager_secret" "databricks_config" {
  count = local.has_serving_endpoint_access ? 1 : 0
  name  = "databricks/workspace-tf-tokens/${var.workspace_name}-${var.aws_region}"
}

data "aws_secretsmanager_secret_version" "databricks_config" {
  count     = local.has_serving_endpoint_access ? 1 : 0
  secret_id = data.aws_secretsmanager_secret.databricks_config[0].id
}

# Data Engineering group for access control
data "databricks_group" "data_eng" {
  count        = local.has_serving_endpoint_access ? 1 : 0
  display_name = "databricks-${var.workspace_name}-${var.aws_region}-data-eng"
}

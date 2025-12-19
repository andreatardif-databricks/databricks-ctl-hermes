# ==============================================================================
# DATADOG SECRET SCOPE
# ==============================================================================
# Syncs Datadog API key from AWS Secrets Manager (data-sandbox account)
# to a Databricks secret scope for use by pipelines.
#
# PREREQUISITES:
# 1. The secret in data-sandbox (851725615284) must have a resource-based policy
#    that allows the ctl-databricks account (135624721198) to read it.
#    See: terraform-root-modules for the cross-account policy configuration.

# ==============================================================================
# DATADOG API KEY FROM DATA-SANDBOX (via cross-account policy)
# ==============================================================================

data "aws_secretsmanager_secret" "datadog_api_key" {
  arn = var.datadog_api_key_secret_arn
}

data "aws_secretsmanager_secret_version" "datadog_api_key" {
  secret_id = data.aws_secretsmanager_secret.datadog_api_key.id
}

# ==============================================================================
# DATABRICKS SECRET SCOPE FOR DATADOG
# ==============================================================================

module "datadog_secret_scope" {
  source = "../../../modules/databricks/secret-scope"

  scope_name = "datadog"

  secrets = {
    "api-key" = data.aws_secretsmanager_secret_version.datadog_api_key.secret_string
  }

  # Grant read access to data engineering group
  acls = {
    (data.databricks_group.data_eng.display_name) = "READ"
  }
}

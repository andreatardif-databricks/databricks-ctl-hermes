# ==============================================================================
# DATADOG SECRET SCOPE
# ==============================================================================
# Syncs Datadog API key from AWS Secrets Manager to a Databricks secret scope.
#
# The Datadog API key secret is managed by the essential module in this account.
# Since both are in the same ctl-databricks account (135624721198), we can read
# the secret directly without cross-account policies.

# ==============================================================================
# DATADOG API KEY FROM SECRETS MANAGER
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

  # Grant read access to data engineering group and all users
  # "users" is needed for serverless workloads (DLT pipelines) which run
  # under Databricks-managed service principals
  acls = {
    (data.databricks_group.data_eng.display_name) = "READ"
    "users"                                       = "READ"
  }
}

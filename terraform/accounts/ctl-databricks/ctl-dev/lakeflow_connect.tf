# ==============================================================================
# LAKEFLOW CONNECT CDC CONNECTIONS
# ==============================================================================
# Unity Catalog connections for Lakeflow Connect CDC pipelines
#
# IMPORTANT NOTES:
# 1. Connections require database credentials stored in AWS Secrets Manager
# 2. Cross-account access enabled via resource policy on the secret (PR #1571 in terraform-root-modules)
# 3. The databricks_cdc_ro user must exist in the source database
# 4. Lakeflow Connect is in private preview - contact Databricks for access

# ==============================================================================
# CHIMERA-DEV DATABASE CREDENTIALS (from preprod account via cross-account policy)
# ==============================================================================
# The secret in preprod (533267194638) has a resource-based policy that allows
# the ctl-databricks account (135624721198) to read it directly.

data "aws_secretsmanager_secret" "chimera_dev_db_creds" {
  arn = var.chimera_dev_secret_arn
}

data "aws_secretsmanager_secret_version" "chimera_dev_db_creds" {
  secret_id = data.aws_secretsmanager_secret.chimera_dev_db_creds.id
}

locals {
  chimera_dev_creds = jsondecode(data.aws_secretsmanager_secret_version.chimera_dev_db_creds.secret_string)
}

# ==============================================================================
# CHIMERA-DEV POSTGRESQL CONNECTION (Unity Catalog Connection)
# ==============================================================================
# Creates a Unity Catalog connection object for Lakeflow Connect CDC pipeline
# to ingest data from chimera-dev PostgreSQL database.

module "chimera_dev_connection" {
  source = "../../../modules/databricks/connection"

  name            = "chimera-dev-postgresql"
  connection_type = "POSTGRESQL"
  comment         = "Lakeflow Connect CDC connection to chimera-dev PostgreSQL database"

  host     = local.chimera_dev_creds.host
  port     = local.chimera_dev_creds.port
  user     = local.chimera_dev_creds.username
  password = local.chimera_dev_creds.password

  owner = data.databricks_group.data_eng.display_name

  properties = {
    purpose     = "lakeflow-connect-cdc"
    environment = "dev"
    source_db   = local.chimera_dev_creds.dbname
    managed_by  = "terraform"
    workspace   = var.workspace_name
  }
}

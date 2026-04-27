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
# ==============================================================================
# CTL-DBX-LFC-POC SALESFORCE CONNECTION GRANTS
# ==============================================================================
# ctl-dbx-lfc-poc is a SALESFORCE/OAUTH_U2M connection created outside of
# Terraform. The connection module is called with no host/user/password so it
# manages grants only (no databricks_connection resource is created).
#
# databricks_grants uses a replace (PUT) API — all principals requiring access
# must appear in grants_list to avoid unintentionally dropping grants.
#
# This stack manages the full principal set for this metastore-scoped
# connection to avoid cross-workspace last-write-wins grant drift.

# Migrate existing grants state from the standalone resource to the module.
moved {
  from = databricks_grants.salesforce_connection
  to   = module.ctl_dbx_lfc_poc.databricks_grants.this["default"]
}

module "ctl_dbx_lfc_poc" {
  source = "../../../modules/databricks/connection"

  # Existing Salesforce OAUTH_U2M connection — no host/user/password means the
  # module manages grants only without creating a databricks_connection resource.
  # DEPRECATED: This connection is being replaced by ctl-dev-salesforce.
  # Remove this block once ctl-dev-salesforce is fully operational.
  name = "ctl-dbx-lfc-poc"

  grants_list = [
    # Workspace admin group that operates pipelines.
    { principal = data.databricks_group.data_eng.display_name, privileges = ["MANAGE", "USE_CONNECTION"] },

    # ctl-dev deploy and run-as service principals.
    { principal = data.databricks_service_principal.github_actions.application_id, privileges = ["MANAGE", "USE_CONNECTION"] },
    { principal = local.run_as_service_principal_application_ids["salesforce"], privileges = ["MANAGE", "USE_CONNECTION"] },

    # v4c principals that also require access to this shared connection.
    { principal = "databricks-ctl-external-contractors-us-east-1-v4c", privileges = ["MANAGE", "USE_CONNECTION"] },
    { principal = "407850fe-3c66-4a50-9cee-eb87842d4cc1", privileges = ["MANAGE", "USE_CONNECTION"] }, # v4c deploy SP
    { principal = "492e838a-370b-475f-938a-a177eb6cdd9f", privileges = ["MANAGE", "USE_CONNECTION"] }, # v4c hermes run-as SP
    { principal = "dece6799-66a3-48af-8051-af2e79434875", privileges = ["MANAGE", "USE_CONNECTION"] }, # v4c salesforce run-as SP
  ]
}

# ==============================================================================
# CTL-DEV-SALESFORCE CONNECTION GRANTS
# ==============================================================================
# ctl-dev-salesforce is the production-named replacement for ctl-dbx-lfc-poc.
# It is a SALESFORCE/OAUTH_U2M connection created outside of Terraform (OAuth
# U2M requires a human-driven browser flow). The connection module is called
# with no host/user/password so it manages grants only.
#
# Points at the Salesforce sandbox (is_sandbox: true).
# Created by a Databricks admin via the workspace UI.

module "ctl_dev_salesforce" {
  source = "../../../modules/databricks/connection"

  # Existing Salesforce OAUTH_U2M connection — no host/user/password means the
  # module manages grants only without creating a databricks_connection resource.
  name = "ctl-dev-salesforce"

  grants_list = [
    # Workspace admin group that operates pipelines.
    { principal = data.databricks_group.data_eng.display_name, privileges = ["MANAGE", "USE_CONNECTION"] },

    # ctl-dev deploy and run-as service principals.
    { principal = data.databricks_service_principal.github_actions.application_id, privileges = ["MANAGE", "USE_CONNECTION"] },
    { principal = local.run_as_service_principal_application_ids["salesforce"], privileges = ["MANAGE", "USE_CONNECTION"] },

    # v4c principals that also require access to this shared connection.
    { principal = "databricks-ctl-external-contractors-us-east-1-v4c", privileges = ["MANAGE", "USE_CONNECTION"] },
    { principal = "407850fe-3c66-4a50-9cee-eb87842d4cc1", privileges = ["MANAGE", "USE_CONNECTION"] }, # v4c deploy SP
    { principal = "492e838a-370b-475f-938a-a177eb6cdd9f", privileges = ["MANAGE", "USE_CONNECTION"] }, # v4c hermes run-as SP
    { principal = "dece6799-66a3-48af-8051-af2e79434875", privileges = ["MANAGE", "USE_CONNECTION"] }, # v4c salesforce run-as SP
  ]
}

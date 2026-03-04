/**
 * # Databricks Unity Catalog Connection Module
 *
 * Creates a **Unity Catalog connection** for external data sources (PostgreSQL, MySQL, etc.)
 * for use with Lakeflow Connect CDC pipelines.
 *
 * ## What is a Unity Catalog Connection?
 * A Unity Catalog connection is a securable object that stores connection details
 * to external databases. These connections are registered in the Unity Catalog
 * metastore and can be used by Lakeflow Connect to ingest data via CDC.
 *
 * See: https://docs.databricks.com/en/connect/unity-catalog/index.html
 *
 * ## Supported Connection Types
 * - POSTGRESQL
 * - MYSQL
 * - SNOWFLAKE
 * - REDSHIFT
 * - SQLDW (Azure Synapse)
 * - SQLSERVER
 * - DATABRICKS
 *
 * ## Usage
 * ```hcl
 * module "chimera_connection" {
 *   source = "../../../modules/databricks/connection"
 *
 *   name            = "chimera-dev-postgresql"
 *   connection_type = "POSTGRESQL"
 *   comment         = "Lakeflow Connect CDC connection to chimera-dev"
 *   host            = "chimera-dev.xxxxx.us-east-1.rds.amazonaws.com"
 *   port            = 5432
 *   user            = "databricks_cdc_ro"
 *   password        = var.db_password
 *   owner           = "data-eng-group"
 *
 *   properties = {
 *     purpose     = "lakeflow-connect-cdc"
 *     environment = "dev"
 *   }
 * }
 * ```
 */

# ==============================================================================
# UNITY CATALOG CONNECTION (databricks_connection)
# ==============================================================================
# This resource creates a connection object in Unity Catalog that stores
# credentials and connection details for external databases.
#
# The connection is registered at the metastore level and can be used by:
# - Lakeflow Connect CDC pipelines
# - Lakehouse Federation queries
# - Foreign catalogs
# ==============================================================================

resource "databricks_connection" "this" {
  name            = var.name
  connection_type = var.connection_type
  comment         = var.comment
  owner           = var.owner

  options = {
    host     = var.host
    port     = tostring(var.port)
    user     = var.user
    password = var.password
  }

  properties = var.properties
}

# ==============================================================================
# GRANTS
# ==============================================================================

resource "databricks_grants" "this" {
  for_each = var.grants_list != null && length(var.grants_list) > 0 ? { "default" = true } : {}

  connection = databricks_connection.this.name

  dynamic "grant" {
    for_each = var.grants_list
    content {
      principal  = grant.value.principal
      privileges = grant.value.privileges
    }
  }
}

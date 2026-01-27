# ==============================================================================
# CTL-EXTERNAL-CONTRACTORS CATALOG CONFIGURATION
# ==============================================================================
# Manages schema permissions using role-based permission matrix
#
# IMPORTANT NOTES:
# 1. This grants access to existing V4C catalogs (managed by Wakanda)
# 2. State is stored in: hermes-ctl-databricks-terraform-state bucket
# 3. V4C catalogs are managed separately with their own state
# 4. Uses new role-based permission pattern for improved scalability

# ==============================================================================
# PRINCIPAL DEFINITIONS
# ==============================================================================
# Centralized mapping of principal keys to their resolved IDs

locals {
  databricks_principals = {
    "group:v4c"     = data.databricks_group.data_eng.display_name
    "sp:hermes-dev" = data.databricks_service_principal.run_as_sp.application_id
  }

  # Define permission matrix for schemas (schema -> principal -> role)
  external_contractors_schema_permissions = {
    "ctl_external_contractors_v4c_raw.chimeradb" = {
      "group:v4c"     = "admin"
      "sp:hermes-dev" = "admin"
    }
    # NOTE: Permissions for ctl_dev_transformation.alchemerdb_privateai are granted
    # from ctl-dev workspace, not here, because the catalog is bound as read-only.
    # Grants on read-only bound catalogs must originate from the owning workspace.
  }
}

# ==============================================================================
# SCHEMA CREATION AND PERMISSIONS
# ==============================================================================
# Create schemas in existing V4C catalogs

module "schemas" {
  source = "../../../modules/databricks/schema"

  metastore_id = var.metastore_id

  # Create chimera schema in V4C raw catalog
  schemas = {
    "raw.chimera" = {
      catalog_name = "ctl_external_contractors_v4c_raw"
      schema_name  = "chimeradb"
      comment      = "Chimera project schema for external contractors"
    }
  }

  # Grant schema-level permissions
  principals         = local.databricks_principals
  schema_permissions = local.external_contractors_schema_permissions

  depends_on = [
    data.databricks_group.data_eng,
    data.databricks_service_principal.run_as_sp
  ]
}

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - STORAGE CREDENTIAL
# ==============================================================================
# Storage credential for reading redpanda-ingest-raw bucket from data-sandbox
# (Managed in ctl-dev workspace, referenced here for shared access)

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - EXTERNAL LOCATION
# ==============================================================================
# External location for redpanda-ingest-raw bucket
# (Managed in ctl-dev workspace, including ALL grants to avoid state conflicts)
#
# IMPORTANT: Do NOT add a separate databricks_grants resource here!
# The databricks_grants resource uses PUT API (replaces all grants), not PATCH.
# Multiple Terraform states managing the same resource will overwrite each other.
# All grants for this external location are managed in ctl-dev/unity_catalog.tf
# where the external location is created.

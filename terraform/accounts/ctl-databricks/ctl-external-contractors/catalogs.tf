# ==============================================================================
# CTL-EXTERNAL-CONTRACTORS CATALOG CONFIGURATION
# ==============================================================================
# Manages catalog permissions for external contractors workspace using role-based pattern
# Grants service principal access to ctl_external_contractors_v4c catalogs
# Uses new role-based permission matrix for improved scalability

# ==============================================================================
# PRINCIPAL DEFINITIONS
# ==============================================================================
# Centralized mapping of principal keys to their resolved IDs

locals {
  databricks_principals = {
    "sp:github-actions-hermes"   = module.github_actions_service_principal.application_id
    "group:external_contractors" = data.databricks_group.external_contractors.id
  }

  # Define permission matrix for external contractors catalogs
  external_contractors_catalog_permissions = {
    "ctl_external_contractors_v4c_raw" = {
      "sp:github-actions-hermes"   = "admin"
      "group:external_contractors" = "admin"
    }
    "ctl_external_contractors_v4c_bronze" = {
      "sp:github-actions-hermes"   = "admin"
      "group:external_contractors" = "admin"
    }
    "ctl_external_contractors_v4c_silver" = {
      "sp:github-actions-hermes"   = "admin"
      "group:external_contractors" = "admin"
    }
  }
}

# ==============================================================================
# CATALOG CREATION AND PERMISSIONS (Managed by Wakanda)
# ==============================================================================
# Catalogs are managed by Wakanda, just grant permissions to existing ones

module "catalog_creation_and_permissions" {
  source = "../../../modules/databricks/catalog"

  metastore_id   = var.metastore_id
  workspace_id   = var.workspace_id
  workspace_name = var.workspace_name

  # Don't create new catalogs, just grant permissions to existing ones
  catalogs = {}

  # NEW: Role-based permission configuration
  principals          = local.databricks_principals
  catalog_permissions = local.external_contractors_catalog_permissions

  depends_on = [module.github_actions_service_principal]
}

# ==============================================================================
# SCHEMA CREATION AND PERMISSIONS
# ==============================================================================
# Create chimera schema in existing ctl_external_contractors_v4c catalogs

module "schemas" {
  source = "../../../modules/databricks/schema"

  metastore_id = var.metastore_id

  # Create chimera schema
  schemas = {
    "ctl_external_contractors_v4c_raw.chimera" = {
      catalog_name = "ctl_external_contractors_v4c_raw"
      schema_name  = "chimeradb"
      comment      = "Chimera project schema"
    }
  }

  # No schema-level grants needed - ALL_PRIVILEGES on catalog cascades down
  # If schema-level permissions are needed, they can be configured like:
  # principals          = local.databricks_principals
  # schema_permissions = {
  #   "ctl_external_contractors_v4c_raw.chimeradb" = {
  #     "sp:github-actions-hermes"   = "admin"
  #     "group:external_contractors" = "read_write"
  #   }
  # }

  depends_on = [
    module.github_actions_service_principal,
    module.catalog_creation_and_permissions
  ]
}

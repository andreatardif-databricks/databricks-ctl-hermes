# ==============================================================================
# CTL-DEV CATALOG CONFIGURATION
# ==============================================================================
# Manages catalog and schema permissions using role-based permission matrix
# 
# IMPORTANT NOTES:
# 1. This grants access to existing Wakanda catalogs
# 2. State is stored in: hermes-ctl-databricks-terraform-state bucket
# 3. Wakanda catalogs are managed separately with their own state
# 4. Uses new role-based permission pattern for improved scalability

# ==============================================================================
# PRINCIPAL DEFINITIONS
# ==============================================================================
# Centralized mapping of principal keys to their resolved IDs

locals {
  databricks_principals = {
    "sp:github-actions-hermes" = module.github_actions_service_principal.application_id
    "group:data_eng"           = data.databricks_group.data_eng.id
  }

  # Define permission matrix for catalogs (catalog -> principal -> role)
  dev_catalog_permissions = {
    "ctl_dev_raw" = {
      "sp:github-actions-hermes" = "admin"
      "group:data_eng"           = "admin"
    }
    "ctl_dev_bronze" = {
      "sp:github-actions-hermes" = "admin"
      "group:data_eng"           = "admin"
    }
    "ctl_dev_silver" = {
      "sp:github-actions-hermes" = "admin"
      "group:data_eng"           = "admin"
    }
  }
}

# ==============================================================================
# CATALOG CREATION AND PERMISSIONS
# ==============================================================================
# Create catalogs and grant access using role-based permissions

module "catalog_creation_and_permissions" {
  source = "../../../modules/databricks/catalog"

  metastore_id   = var.metastore_id
  workspace_id   = var.workspace_id
  workspace_name = var.workspace_name

  # Create catalogs for ctl-dev workspace
  catalogs = {
    "ctl_dev_raw" = {
      comment = "Raw data catalog for CTL Dev workspace"
    }
    "ctl_dev_bronze" = {
      comment = "Bronze layer catalog for CTL Dev workspace"
    }
    "ctl_dev_silver" = {
      comment = "Silver layer catalog for CTL Dev workspace"
    }
  }

  # NEW: Role-based permission configuration
  principals          = local.databricks_principals
  catalog_permissions = local.dev_catalog_permissions

  depends_on = [module.github_actions_service_principal]
}

# ==============================================================================
# SCHEMA CREATION AND PERMISSIONS
# ==============================================================================
# Create schemas in existing catalogs

module "schemas" {
  source = "../../../modules/databricks/schema"

  metastore_id = var.metastore_id

  # Create chimera schema
  schemas = {
    "raw.chimera" = {
      catalog_name = "ctl_dev_raw"
      schema_name  = "chimeradb"
      comment      = "Chimera project schema"
    }
  }

  # No schema-level grants needed - ALL_PRIVILEGES on catalog cascades down
  # If schema-level permissions are needed, they can be configured like:
  # principals          = local.databricks_principals
  # schema_permissions = {
  #   "ctl_dev_raw.chimeradb" = {
  #     "sp:github-actions-hermes" = "admin"
  #     "group:data_eng"           = "read_write"
  #   }
  # }

  depends_on = [
    module.github_actions_service_principal,
    module.catalog_creation_and_permissions
  ]
}

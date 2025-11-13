# ==============================================================================
# CTL-DEV CATALOG CONFIGURATION
# ==============================================================================
# Manages catalog and schema permissions using split modules
# 
# IMPORTANT NOTES:
# 1. This grants access to existing Wakanda catalogs
# 2. State is stored in: hermes-ctl-databricks-terraform-state bucket
# 3. Wakanda catalogs are managed separately with their own state
# 4. Uses new databricks-catalog and databricks-schema modules

# ==============================================================================
# CATALOG PERMISSIONS
# ==============================================================================
# Grant access to existing Wakanda catalogs

module "catalog_permissions" {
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

  # Grant permissions to service principals
  service_principal_grants = [
    {
      # GitHub Actions Service Principal for Hermes
      service_principal_application_id = module.github_actions_service_principal.application_id

      # Catalog-level permissions for existing Wakanda catalogs
      catalog_grants = [
        {
          catalog_name = "ctl_dev_raw"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_dev_bronze"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_dev_silver"
          privileges   = ["ALL_PRIVILEGES"]
        }
      ]
    }
  ]

  # Grant permissions to groups
  group_grants = [
    {
      # Data Engineering Group
      group_principal_id = data.databricks_group.data_eng.id

      # Catalog-level permissions for existing Wakanda catalogs
      catalog_grants = [
        {
          catalog_name = "ctl_dev_raw"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_dev_bronze"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_dev_silver"
          privileges   = ["ALL_PRIVILEGES"]
        }
      ]
    }
  ]

  depends_on = [module.github_actions_service_principal]
}

# ==============================================================================
# SCHEMA CREATION AND PERMISSIONS (Example - Commented Out)
# ==============================================================================
# Uncomment and modify to create schemas in existing catalogs

module "schemas" {
  source = "../../../modules/databricks/schema"

  metastore_id = var.metastore_id

  # Example: Create a schema and grant permissions
  schemas = {
    "raw.chimera" = {
      catalog_name = "ctl_dev_raw"
      schema_name  = "chimeradb"
      comment      = "Chimera project schema"
    }
  }

  # No schema-level grants needed - ALL_PRIVILEGES on catalog cascades down

  depends_on = [module.catalog_permissions]
}

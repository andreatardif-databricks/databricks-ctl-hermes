# ==============================================================================
# CTL-EXTERNAL-CONTRACTORS CATALOG CONFIGURATION
# ==============================================================================
# Manages catalog permissions for external contractors workspace
# Grants service principal access to ctl_external_contractors catalogs
# Uses new databricks-catalog module

# ==============================================================================
# CATALOG PERMISSIONS (Managed by Wakanda)
# ==============================================================================
# Catalogs are managed by Wakanda, commented out to avoid conflicts

module "catalog_permissions" {
  source = "../../../modules/databricks/catalog"

  metastore_id   = var.metastore_id
  workspace_id   = var.workspace_id
  workspace_name = var.workspace_name

  # Don't create new catalogs, just grant permissions to existing ones
  catalogs = {}

  # Grant permissions to service principals
  service_principal_grants = [
    {
      # GitHub Actions Service Principal for External Contractors
      service_principal_application_id = module.github_actions_service_principal.application_id
      
      # Catalog-level permissions for ctl_external_contractors (Voice for Change) catalogs
      catalog_grants = [
        {
          catalog_name = "ctl_external_contractors_bronze"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_external_contractors_silver"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_external_contractors_raw"
          privileges   = ["ALL_PRIVILEGES"]
        }
      ]
    }
  ]

  # Grant permissions to groups
  group_grants = [
    {
      # Voice for Change (V4C) Group
      group_name = data.databricks_group.data_eng.display_name
      
      # Catalog-level permissions for ctl_external_contractors catalogs
      catalog_grants = [
        {
          catalog_name = "ctl_external_contractors_bronze"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_external_contractors_silver"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_external_contractors_raw"
          privileges   = ["ALL_PRIVILEGES"]
        }
      ]
    }
  ]

  depends_on = [module.github_actions_service_principal]
}

# ==============================================================================
# SCHEMA CREATION AND PERMISSIONS
# ==============================================================================
# Create alchemy schema in existing ctl_external_contractors catalogs

module "schemas" {
  source = "../../../modules/databricks/schema"

  metastore_id = var.metastore_id

  # Create chimera schema
  schemas = {
    "ctl_external_contractors_raw.chimera" = {
      catalog_name = "ctl_external_contractors_raw"
      schema_name  = "chimera"
      comment      = "Chimera project schema"
    }
  }

  # No schema-level grants needed - ALL_PRIVILEGES on catalog cascades down
  
  depends_on = [module.github_actions_service_principal]
}

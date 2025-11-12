# ==============================================================================
# CTL-EXTERNAL-CONTRACTORS CATALOG CONFIGURATION
# ==============================================================================
# Manages catalog permissions for external contractors workspace
# Grants service principal access to Voice for Change (V4C) catalogs
# Uses new databricks-catalog module

# ==============================================================================
# CATALOG PERMISSIONS (Managed by Wakanda)
# ==============================================================================
# Catalogs are managed by Wakanda, commented out to avoid conflicts

# module "catalog_permissions" {
#   source = "../../../modules/databricks-catalog"
#
#   metastore_id   = var.metastore_id
#   workspace_id   = var.workspace_id
#   workspace_name = var.workspace_name
#
#   # Don't create new catalogs, just grant permissions to existing ones
#   catalogs = {}
#
#   # Grant permissions to service principals
#   service_principal_grants = [
#     {
#       # GitHub Actions Service Principal for External Contractors
#       service_principal_application_id = module.github_actions_service_principal.application_id
#       
#       # Catalog-level permissions for V4C (Voice for Change) catalogs
#       catalog_grants = [
#         {
#           catalog_name = "ctl_external_contractors_v4c_bronze"
#           privileges   = ["ALL_PRIVILEGES"]
#         },
#         {
#           catalog_name = "ctl_external_contractors_v4c_silver"
#           privileges   = ["ALL_PRIVILEGES"]
#         },
#         {
#           catalog_name = "ctl_external_contractors_v4c_raw"
#           privileges   = ["ALL_PRIVILEGES"]
#         }
#       ]
#     }
#   ]
#
#   depends_on = [module.github_actions_service_principal]
# }

# ==============================================================================
# SCHEMA CREATION AND PERMISSIONS
# ==============================================================================
# Create alchemy schema in existing V4C catalogs

module "schemas" {
  source = "../../../modules/databricks-schema"

  metastore_id = var.metastore_id

  # Create alchemy schema
  schemas = {
    "v4c_raw.alchemy" = {
      catalog_name = "ctl_external_contractors_v4c_raw"
      schema_name  = "alchemy"
      comment      = "Alchemy project schema"
    }
  }

  # Grant schema-level permissions
  service_principal_grants = [
    {
      service_principal_application_id = module.github_actions_service_principal.application_id
      schema_grants = [
        {
          catalog_name = "ctl_external_contractors_v4c_raw"
          schema_name  = "alchemy"
          privileges   = ["ALL_PRIVILEGES"]
        }
      ]
    }
  ]

  depends_on = [module.github_actions_service_principal]
}

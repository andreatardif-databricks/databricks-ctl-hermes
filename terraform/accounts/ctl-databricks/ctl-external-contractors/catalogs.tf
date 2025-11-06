# ==============================================================================
# CTL-EXTERNAL-CONTRACTORS CATALOG CONFIGURATION
# ==============================================================================
# Manages catalog permissions for external contractors workspace
# Grants service principal access to Voice for Change (V4C) catalogs

module "catalogs" {
  source = "../../../modules/workspace-catalogs"

  metastore_id   = var.metastore_id
  workspace_id   = var.workspace_id
  workspace_name = var.workspace_name

  # Grant permissions to service principals
  service_principal_grants = [
    {
      # GitHub Actions Service Principal for External Contractors
      service_principal_application_id = module.github_actions_service_principal.application_id
      
      # Catalog-level permissions for V4C (Voice for Change) catalogs
      catalog_grants = [
        {
          catalog_name = "ctl_external_contractors_v4c_bronze"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_external_contractors_v4c_silver"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_external_contractors_v4c_raw"
          privileges   = ["ALL_PRIVILEGES"]
        }
      ]
    }
  ]

  depends_on = [module.github_actions_service_principal]
}

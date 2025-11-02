# ==============================================================================
# CTL-DEV CATALOG CONFIGURATION
# ==============================================================================
# Creates Hermes-specific catalogs and manages permissions
# 
# IMPORTANT NOTES:
# 1. This creates NEW catalogs separate from Wakanda's catalogs
# 2. To grant access to existing Wakanda catalogs, use catalogs = {}
# 3. State is stored in: hermes-ctl-databricks-terraform-state bucket
# 4. Wakanda catalogs are managed separately with their own state

module "catalogs" {
  source = "../../../modules/workspace-catalogs"

  metastore_id   = data.databricks_current_metastore.this.metastore_id
  workspace_id   = data.databricks_current_workspace.this.workspace_id
  workspace_name = var.workspace_name

  # Define Hermes-specific catalogs to create
  # Comment out if you only want to grant access to existing Wakanda catalogs
#   catalogs = {
#     hermes = {
#       comment       = "Hermes/Chimera project catalog"
#       force_destroy = false
#       schemas = [
#         {
#           name    = "raw"
#           comment = "Raw data from Chimera CDC"
#         },
#         {
#           name    = "processed"
#           comment = "Processed Chimera data"
#         }
#       ]
#     }
#   }

  # Grant permissions to service principals
  service_principal_grants = [
    {
      # GitHub Actions Service Principal for Hermes
      service_principal_application_id = module.github_actions_service_principal.application_id
      
      # Catalog-level permissions
        catalog_grants = [
          {
            catalog_name = "ctl_dev_hermes"
            privileges   = ["ALL_PRIVILEGES"]
          },
          {
            catalog_name = "ctl_dev_landing"
            privileges   = ["ALL_PRIVILEGES"]
          },
          {
            catalog_name = "ctl_dev_transformation"
            privileges   = ["ALL_PRIVILEGES"]
          },
          {
            catalog_name = "ctl_dev_presentation"
            privileges   = ["ALL_PRIVILEGES"]
          }
        ]
      
      # Schema-level permissions - removed as catalog-level permissions are sufficient
      # Permissions will be inherited from catalog level
    }
  ]

  depends_on = [module.github_actions_service_principal]
}

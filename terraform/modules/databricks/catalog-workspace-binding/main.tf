# ==============================================================================
# DATABRICKS CATALOG WORKSPACE BINDING MODULE
# ==============================================================================
# Binds existing catalogs to additional workspaces for cross-workspace access

terraform {
  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.0"
    }
  }
}

# ==============================================================================
# BIND CATALOG TO WORKSPACE
# ==============================================================================

resource "databricks_workspace_binding" "main" {
  securable_name = var.catalog_name
  securable_type = "catalog"
  workspace_id   = var.workspace_id
  binding_type   = var.binding_type

  depends_on = [var.depends_on_resources]
}

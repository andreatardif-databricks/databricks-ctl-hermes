# ==============================================================================
# DATABRICKS CATALOG WORKSPACE BINDING MODULE OUTPUTS
# ==============================================================================

output "catalog_name" {
  description = "Name of the bound catalog"
  value       = databricks_catalog_workspace_binding.main.catalog_name
}

output "workspace_id" {
  description = "Workspace ID the catalog is bound to"
  value       = databricks_catalog_workspace_binding.main.workspace_id
}

output "binding_type" {
  description = "Type of binding applied"
  value       = databricks_catalog_workspace_binding.main.binding_type
}

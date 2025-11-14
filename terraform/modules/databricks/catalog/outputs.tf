# ==============================================================================
# DATABRICKS CATALOG MODULE OUTPUTS
# ==============================================================================

output "catalogs_created" {
  description = "Map of created catalogs"
  value = {
    for key, catalog in databricks_catalog.main : key => {
      id   = catalog.id
      name = catalog.name
    }
  }
}

output "catalog_grants_applied" {
  description = "List of catalogs that have grants applied"
  value       = keys(local.catalog_grants_by_catalog)
}

output "catalog_names" {
  description = "Map of catalog keys to full catalog names"
  value = {
    for key, catalog in databricks_catalog.main : key => catalog.name
  }
}

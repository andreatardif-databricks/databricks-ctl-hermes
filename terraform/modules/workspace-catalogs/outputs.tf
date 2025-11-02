output "catalogs_created" {
  description = "Map of created catalogs"
  value = {
    for key, catalog in databricks_catalog.main : key => {
      id   = catalog.id
      name = catalog.name
    }
  }
}

output "schemas_created" {
  description = "Map of created schemas"
  value = {
    for key, schema in databricks_schema.main : key => {
      id           = schema.id
      catalog_name = schema.catalog_name
      schema_name  = schema.name
    }
  }
}

output "catalog_grants_applied" {
  description = "List of catalogs that have grants applied"
  value       = keys(local.catalog_grants_by_catalog)
}

# Schema grants output removed as schema-level permissions are no longer used
# output "schema_grants_applied" {
#   description = "List of schemas that have grants applied"
#   value       = keys(local.schema_grants_by_schema)
# }

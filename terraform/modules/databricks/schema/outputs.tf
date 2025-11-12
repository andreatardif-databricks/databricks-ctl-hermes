# ==============================================================================
# DATABRICKS SCHEMA MODULE OUTPUTS
# ==============================================================================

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

output "schema_grants_applied" {
  description = "List of schemas that have grants applied"
  value       = keys(local.schema_grants_by_schema)
}

output "schema_full_names" {
  description = "Map of schema keys to full schema names (catalog.schema)"
  value = {
    for key, schema in databricks_schema.main : key => "${schema.catalog_name}.${schema.name}"
  }
}

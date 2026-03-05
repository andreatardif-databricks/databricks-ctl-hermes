# ==============================================================================
# OUTPUTS
# ==============================================================================

output "connection_id" {
  description = "Unique ID of the Unity Catalog connection"
  value       = try(databricks_connection.this[0].connection_id, null)
}

output "name" {
  description = "Name of the connection"
  value       = try(databricks_connection.this[0].name, var.name)
}

output "full_name" {
  description = "Full name of the connection in Unity Catalog"
  value       = try(databricks_connection.this[0].full_name, null)
}

output "metastore_id" {
  description = "Metastore ID where the connection is registered"
  value       = try(databricks_connection.this[0].metastore_id, null)
}

output "url" {
  description = "URL of the remote data source"
  value       = try(databricks_connection.this[0].url, null)
}

output "connection_type" {
  description = "Type of the connection"
  value       = try(databricks_connection.this[0].connection_type, null)
}

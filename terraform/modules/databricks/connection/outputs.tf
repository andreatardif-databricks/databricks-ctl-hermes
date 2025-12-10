# ==============================================================================
# OUTPUTS
# ==============================================================================

output "connection_id" {
  description = "Unique ID of the Unity Catalog connection"
  value       = databricks_connection.this.connection_id
}

output "name" {
  description = "Name of the connection"
  value       = databricks_connection.this.name
}

output "full_name" {
  description = "Full name of the connection in Unity Catalog"
  value       = databricks_connection.this.full_name
}

output "metastore_id" {
  description = "Metastore ID where the connection is registered"
  value       = databricks_connection.this.metastore_id
}

output "url" {
  description = "URL of the remote data source"
  value       = databricks_connection.this.url
}

output "connection_type" {
  description = "Type of the connection"
  value       = databricks_connection.this.connection_type
}

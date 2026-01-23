# ==============================================================================
# OUTPUTS
# ==============================================================================

output "scope_name" {
  description = "The name of the created secret scope"
  value       = databricks_secret_scope.this.name
}

output "scope_id" {
  description = "The ID of the created secret scope"
  value       = databricks_secret_scope.this.id
}

output "secret_keys" {
  description = "List of secret keys created in the scope"
  value       = keys(var.secrets)
}

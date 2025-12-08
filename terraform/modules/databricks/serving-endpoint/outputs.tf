# ==============================================================================
# DATABRICKS SERVING ENDPOINT MODULE OUTPUTS
# ==============================================================================

output "endpoint_ids" {
  description = "Map of endpoint names to their serving endpoint IDs"
  value       = { for name in var.endpoint_names : name => local.endpoint_map[name] }
}

output "permission_ids" {
  description = "Map of endpoint names to their permission resource IDs"
  value       = { for k, v in databricks_permissions.endpoint_access : k => v.id }
}

output "endpoints_granted" {
  description = "List of endpoint names that were granted permissions"
  value       = var.endpoint_names
}

output "permission_level" {
  description = "The permission level that was granted"
  value       = var.permission_level
}

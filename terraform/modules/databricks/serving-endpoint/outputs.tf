# ==============================================================================
# DATABRICKS SERVING ENDPOINT MODULE OUTPUTS
# ==============================================================================

output "endpoint_ids" {
  description = "Map of endpoint names to their serving endpoint IDs"
  value       = var.create_endpoint ? { var.endpoint_name = databricks_model_serving.endpoint[0].serving_endpoint_id } : { for name in var.endpoint_names : name => local.endpoint_map[name] }
}

output "endpoint_url" {
  description = "URL of the created endpoint (only populated if create_endpoint = true)"
  value       = var.create_endpoint ? databricks_model_serving.endpoint[0].url : null
}

output "created_endpoint_id" {
  description = "ID of the created endpoint (only populated if create_endpoint = true)"
  value       = var.create_endpoint ? databricks_model_serving.endpoint[0].serving_endpoint_id : null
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

# ==============================================================================
# OUTPUTS
# ==============================================================================

output "id" {
  description = "The ID of the service principal role attachment"
  value       = databricks_service_principal_role.this.id
}

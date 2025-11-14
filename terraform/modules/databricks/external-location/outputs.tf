# ==============================================================================
# OUTPUTS
# ==============================================================================

output "id" {
  description = "The internal ID of the external location"
  value       = databricks_external_location.this.id
}

output "name" {
  description = "The name of the external location"
  value       = databricks_external_location.this.name
}

output "url" {
  description = "The cloud storage URL of the external location"
  value       = databricks_external_location.this.url
}

output "credential_name" {
  description = "The storage credential name used by the external location"
  value       = databricks_external_location.this.credential_name
}

output "owner" {
  description = "The owner of the external location"
  value       = databricks_external_location.this.owner
}

output "grants_applied" {
  description = "List of principals that have grants on this external location"
  value       = length(var.grants) > 0 ? keys(var.grants) : []
}

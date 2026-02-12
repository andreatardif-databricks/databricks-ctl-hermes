# ==============================================================================
# SERVICE CREDENTIAL OUTPUTS
# ==============================================================================

output "name" {
  description = "Name of the service credential"
  value       = databricks_credential.this.name
}

output "id" {
  description = "ID of the service credential"
  value       = databricks_credential.this.id
}

output "credential_id" {
  description = "Credential ID of the service credential (alias for id)"
  value       = databricks_credential.this.credential_id
}

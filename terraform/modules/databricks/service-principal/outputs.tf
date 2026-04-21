# ==============================================================================
# DATABRICKS SERVICE PRINCIPAL MODULE OUTPUTS
# ==============================================================================

output "service_principal_id" {
  description = "The internal ID of the service principal"
  value       = databricks_service_principal.this.id
}

output "application_id" {
  description = "The application ID (UUID) of the service principal"
  value       = databricks_service_principal.this.application_id
}

output "display_name" {
  description = "The display name of the service principal"
  value       = databricks_service_principal.this.display_name
}

output "obo_token" {
  description = "The OBO token value (sensitive). Null when auth_method != \"obo\"."
  value       = var.auth_method == "obo" && var.create_obo_token ? databricks_obo_token.this[0].token_value : null
  sensitive   = true
}

output "obo_token_id" {
  description = "The ID of the OBO token. Null when auth_method != \"obo\"."
  value       = var.auth_method == "obo" && var.create_obo_token ? databricks_obo_token.this[0].id : null
}

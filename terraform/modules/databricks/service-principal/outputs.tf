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

# ACL principal ID is needed by callers that want to add this SP to another
# rule set (e.g. granting the OAuth-M2M SP run_as access via the OBO SP's
# `run_as_sp_additional_principals`).
output "acl_principal_id" {
  description = "The ACL principal ID of the service principal (e.g. servicePrincipals/<application_id>)."
  value       = databricks_service_principal.this.acl_principal_id
}

# OAuth M2M client_id == application_id by Databricks design; emitted under
# `client_id` so callers building OAuth credential payloads do not have to
# remember the equivalence.
#
# `client_secret` is intentionally NOT exposed as an output. The module's
# built-in `store_token_in_secrets_manager` writer keeps the secret inside the
# module boundary; consumers should pass `secret_manager_arn_for_sp_token`
# rather than reading the secret out and re-wrapping it.
output "client_id" {
  description = "OAuth M2M client_id. Null when auth_method != \"oauth_m2m\"."
  value       = var.auth_method == "oauth_m2m" ? databricks_service_principal.this.application_id : null
}

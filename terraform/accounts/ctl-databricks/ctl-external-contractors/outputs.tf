output "service_principal_id" {
  description = "The internal ID of the service principal"
  value       = module.github_actions_service_principal.service_principal_id
}

output "application_id" {
  description = "The application ID (UUID) of the service principal"
  value       = module.github_actions_service_principal.application_id
}

output "display_name" {
  description = "The display name of the service principal"
  value       = module.github_actions_service_principal.display_name
}

output "obo_token" {
  description = "The OBO token value (sensitive)"
  value       = module.github_actions_service_principal.obo_token
  sensitive   = true
}

output "obo_token_id" {
  description = "The ID of the OBO token"
  value       = module.github_actions_service_principal.obo_token_id
}

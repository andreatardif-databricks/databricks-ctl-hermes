# ==============================================================================
# CTL-DEV GITHUB ACTIONS OUTPUTS
# ==============================================================================

# Service Principal Outputs
output "service_principal_id" {
  description = "The internal ID of the service principal"
  value       = module.github_actions_service_principal.service_principal_id
}

output "service_principal_application_id" {
  description = "The application ID (UUID) of the service principal"
  value       = module.github_actions_service_principal.application_id
}

output "service_principal_display_name" {
  description = "The display name of the service principal"
  value       = module.github_actions_service_principal.display_name
}

output "service_principal_obo_token" {
  description = "The OBO token value (sensitive)"
  value       = module.github_actions_service_principal.obo_token
  sensitive   = true
}

# Secret Manager Outputs
output "secret_name" {
  description = "Name of the secret in AWS Secrets Manager"
  value       = module.databricks_credentials_secret.secret_name
}

output "secret_arn" {
  description = "ARN of the secret in AWS Secrets Manager"
  value       = module.databricks_credentials_secret.secret_arn
}

output "secret_id" {
  description = "ID of the secret in AWS Secrets Manager"
  value       = module.databricks_credentials_secret.secret_id
}

# Combined Output for Easy Reference
output "github_actions_setup" {
  description = "Complete setup information for GitHub Actions"
  value = {
    # Databricks
    databricks_host              = local.databricks_host
    service_principal_id         = module.github_actions_service_principal.service_principal_id
    service_principal_name       = module.github_actions_service_principal.display_name
    
    # AWS Secrets Manager
    aws_secret_name = module.databricks_credentials_secret.secret_name
    aws_secret_arn  = module.databricks_credentials_secret.secret_arn
    aws_region      = data.aws_region.current.name
    
    # GitHub Environment Variables (to be configured)
    github_env_vars = {
      DATABRICKS_SECRET_NAME = module.databricks_credentials_secret.secret_name
      AWS_REGION             = data.aws_region.current.name
    }
  }
  sensitive = false
}

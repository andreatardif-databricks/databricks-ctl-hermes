# ==============================================================================
# OUTPUTS
# ==============================================================================

output "service_principal_id" {
  description = "The Databricks service principal ID"
  value       = module.github_actions_service_principal.service_principal_id
}

output "application_id" {
  description = "The Databricks service principal application ID (client ID)"
  value       = module.github_actions_service_principal.application_id
  sensitive   = true
}

output "secret_arn" {
  description = "ARN of the AWS Secrets Manager secret containing Databricks credentials"
  value       = module.databricks_credentials_secret.secret_arn
}

output "secret_name" {
  description = "Name of the AWS Secrets Manager secret"
  value       = module.databricks_credentials_secret.secret_name
}

output "workspace_info" {
  description = "Workspace connection details"
  sensitive   = true
  value = {
    workspace_name = local.workspace_name
    host           = local.databricks_host
    region         = local.region
  }
}

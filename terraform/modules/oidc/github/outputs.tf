# ==============================================================================
# GITHUB OIDC MODULE OUTPUTS
# ==============================================================================

output "provider_arn" {
  description = "ARN of the GitHub OIDC provider"
  value       = local.oidc_provider_arn
}

output "provider_url" {
  description = "URL of the GitHub OIDC provider"
  value       = local.oidc_provider_url
}

output "provider_created" {
  description = "Whether a new OIDC provider was created (false means existing provider is being used)"
  value       = var.create_oidc_provider
}

output "role_arn" {
  description = "ARN of the GitHub Actions IAM role"
  value       = aws_iam_role.github_actions.arn
}

output "role_name" {
  description = "Name of the GitHub Actions IAM role"
  value       = aws_iam_role.github_actions.name
}

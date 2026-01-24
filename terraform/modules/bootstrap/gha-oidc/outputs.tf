# ==============================================================================
# BOOTSTRAP GHA OIDC MODULE - OUTPUTS
# ==============================================================================

output "role_arn" {
  description = "ARN of the GitHub Actions IAM role"
  value       = module.github_oidc.role_arn
}

output "role_name" {
  description = "Name of the GitHub Actions IAM role"
  value       = module.github_oidc.role_name
}

output "provider_arn" {
  description = "ARN of the GitHub OIDC provider"
  value       = module.github_oidc.provider_arn
}

output "provider_created" {
  description = "Whether a new OIDC provider was created"
  value       = module.github_oidc.provider_created
}

output "iam_policy_json" {
  description = "The generated IAM policy JSON (for debugging/review)"
  value       = local.iam_policy_json
}

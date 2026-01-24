# ==============================================================================
# SPACELIFT DEPLOYMENT ROLE OUTPUTS
# ==============================================================================
# Uses module outputs from: terraform/modules/iam/role/

output "spacelift_deploy_role_arn" {
  description = "ARN of the Spacelift deployment role (full permissions)"
  value       = module.spacelift_deploy_role.role_arn
}

output "spacelift_deploy_role_name" {
  description = "Name of the Spacelift deployment role"
  value       = module.spacelift_deploy_role.role
}

# Backward compatibility (keep existing outputs)
output "terraform_deploy_role_arn" {
  description = "ARN of the Terraform deployment role (alias for spacelift_deploy_role_arn)"
  value       = module.spacelift_deploy_role.role_arn
}

output "terraform_deploy_role_name" {
  description = "Name of the Terraform deployment role (alias for spacelift_deploy_role_name)"
  value       = module.spacelift_deploy_role.role
}

# ==============================================================================
# S3 BUCKET OUTPUTS
# ==============================================================================
# Uses module outputs from: terraform/modules/storage/

output "terraform_state_bucket_id" {
  description = "ID of the Terraform state S3 bucket"
  value       = module.terraform_state_bucket.bucket_id
}

output "terraform_state_bucket_arn" {
  description = "ARN of the Terraform state S3 bucket"
  value       = module.terraform_state_bucket.bucket_arn
}

# ==============================================================================
# GITHUB ACTIONS OIDC OUTPUTS
# ==============================================================================

output "github_actions_role_arn" {
  description = "ARN of the GitHub Actions IAM role"
  value       = var.create_github_oidc_provider ? module.github_oidc[0].role_arn : null
}

output "github_actions_role_name" {
  description = "Name of the GitHub Actions IAM role"
  value       = var.create_github_oidc_provider ? module.github_oidc[0].role_name : null
}

output "github_oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider"
  value       = var.create_github_oidc_provider ? module.github_oidc[0].provider_arn : null
}

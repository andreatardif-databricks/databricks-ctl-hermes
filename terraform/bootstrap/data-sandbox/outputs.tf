# Spacelift Deployment Role
output "spacelift_deploy_role_arn" {
  description = "ARN of the Spacelift deployment role (full permissions)"
  value       = aws_iam_role.spacelift_deploy.arn
}

output "spacelift_deploy_role_name" {
  description = "Name of the Spacelift deployment role"
  value       = aws_iam_role.spacelift_deploy.name
}

# Developer Read-Only Role
output "developer_readonly_role_arn" {
  description = "ARN of the developer read-only role (for local planning)"
  value       = aws_iam_role.developer_readonly.arn
}

output "developer_readonly_role_name" {
  description = "Name of the developer read-only role"
  value       = aws_iam_role.developer_readonly.name
}

# Backward compatibility (keep existing outputs)
output "terraform_deploy_role_arn" {
  description = "ARN of the Terraform deployment role (alias for spacelift_deploy_role_arn)"
  value       = aws_iam_role.spacelift_deploy.arn
}

output "terraform_deploy_role_name" {
  description = "Name of the Terraform deployment role (alias for spacelift_deploy_role_name)"
  value       = aws_iam_role.spacelift_deploy.name
}

# AWS Profile Configuration for Local Use (Developer)
output "aws_profile_config_developer" {
  description = "AWS profile configuration for developers (read-only)"
  value       = <<-EOT
# Add this to your ~/.aws/config file for read-only local planning
[profile ${var.project_name}-${var.environment}-developer]
role_arn = ${aws_iam_role.developer_readonly.arn}
source_profile = ${var.aws_profile}
region = ${var.aws_region}
EOT
}

# GitHub Actions Role
output "github_actions_role_arn" {
  description = "ARN of the GitHub Actions role (for OIDC authentication)"
  value       = var.create_github_oidc_provider ? module.github_oidc[0].role_arn : null
}

output "github_actions_role_name" {
  description = "Name of the GitHub Actions role"
  value       = var.create_github_oidc_provider ? module.github_oidc[0].role_name : null
}

output "github_oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider"
  value       = var.create_github_oidc_provider ? module.github_oidc[0].provider_arn : null
}

# S3 Bucket Outputs
output "terraform_state_bucket_id" {
  description = "ID of the Terraform state S3 bucket"
  value       = aws_s3_bucket.terraform_state.id
}

output "terraform_state_bucket_arn" {
  description = "ARN of the Terraform state S3 bucket"
  value       = aws_s3_bucket.terraform_state.arn
}

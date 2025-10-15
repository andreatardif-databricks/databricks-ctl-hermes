# Spacelift Deployment Role
output "spacelift_deploy_role_arn" {
  description = "ARN of the Spacelift deployment role (full permissions)"
  value       = aws_iam_role.spacelift_deploy.arn
}

output "spacelift_deploy_role_name" {
  description = "Name of the Spacelift deployment role"
  value       = aws_iam_role.spacelift_deploy.name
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

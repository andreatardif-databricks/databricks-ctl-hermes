output "state_bucket_name" {
  description = "Name of the S3 bucket for Terraform state"
  value       = module.terraform_state_bucket.bucket_name
}

output "state_bucket_arn" {
  description = "ARN of the S3 bucket for Terraform state"
  value       = module.terraform_state_bucket.bucket_arn
}

output "account_id" {
  description = "AWS account ID"
  value       = local.account_id
}

output "spacelift_role_arn" {
  description = "ARN of the Spacelift deployment role"
  value       = module.spacelift_deploy_role.role_arn
}

output "spacelift_role_name" {
  description = "Name of the Spacelift deployment role"
  value       = module.spacelift_deploy_role.role
}

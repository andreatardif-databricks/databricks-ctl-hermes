# ==============================================================================
# OUTPUTS
# ==============================================================================

output "instance_profile_arn" {
  description = "ARN of the IAM instance profile"
  value       = module.iam_role.instance_profile_arn
}

output "instance_profile_name" {
  description = "Name of the IAM instance profile"
  value       = module.iam_role.instance_profile_name
}

output "role_arn" {
  description = "ARN of the IAM role"
  value       = module.iam_role.role_arn
}

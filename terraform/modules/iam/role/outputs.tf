output "role" {
  description = "Name of the IAM role"
  value       = local.role_name
}

output "role_arn" {
  description = "ARN of the IAM role"
  value       = var.create_role ? aws_iam_role.this[0].arn : null
}

output "role_id" {
  description = "Unique ID of the IAM role"
  value       = var.create_role ? aws_iam_role.this[0].id : null
}

output "instance_profile_arn" {
  description = "ARN of the IAM instance profile (if created)"
  value       = var.instance_profile ? aws_iam_instance_profile.this[0].arn : null
}

output "instance_profile_name" {
  description = "Name of the IAM instance profile (if created)"
  value       = var.instance_profile ? aws_iam_instance_profile.this[0].name : null
}

output "inline_policy_ids" {
  description = "Map of inline policy names to their IDs"
  value       = { for k, v in aws_iam_role_policy.inline : k => v.id }
}

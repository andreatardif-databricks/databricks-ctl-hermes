output "role" {
  description = "Name of the IAM role"
  value       = aws_iam_role.this.name
}

output "role_arn" {
  description = "ARN of the IAM role"
  value       = aws_iam_role.this.arn
}

output "role_id" {
  description = "Unique ID of the IAM role"
  value       = aws_iam_role.this.id
}

output "instance_profile_arn" {
  description = "ARN of the IAM instance profile (if created)"
  value       = var.instance_profile ? aws_iam_instance_profile.this[0].arn : null
}

output "instance_profile_name" {
  description = "Name of the IAM instance profile (if created)"
  value       = var.instance_profile ? aws_iam_instance_profile.this[0].name : null
}

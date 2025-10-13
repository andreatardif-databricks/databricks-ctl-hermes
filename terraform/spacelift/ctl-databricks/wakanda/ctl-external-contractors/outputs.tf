output "stack_id" {
  description = "ID of the created Spacelift stack"
  value       = spacelift_stack.wakanda.id
}

output "stack_name" {
  description = "Name of the created Spacelift stack"
  value       = spacelift_stack.wakanda.name
}

output "aws_integration_id" {
  description = "ID of the AWS integration (if created)"
  value       = var.create_aws_integration ? spacelift_aws_integration.wakanda[0].id : null
}

output "aws_role_arn" {
  description = "ARN of the IAM role used by Spacelift"
  value       = var.aws_role_arn
}

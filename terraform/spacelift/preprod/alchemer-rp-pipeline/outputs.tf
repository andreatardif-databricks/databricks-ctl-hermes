output "stack_id" {
  description = "ID of the created Spacelift stack"
  value       = module.stack.stack_id
}

output "stack_name" {
  description = "Name of the created Spacelift stack"
  value       = module.stack.stack_name
}

output "stack_url" {
  description = "URL to access the stack in Spacelift UI"
  value       = module.stack.stack_url
}

output "aws_integration_id" {
  description = "ID of the AWS integration (if created)"
  value       = module.stack.aws_integration_id
}

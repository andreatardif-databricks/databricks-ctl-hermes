output "stack_id" {
  description = "ID of the created Spacelift stack"
  value       = spacelift_stack.this.id
}

output "stack_name" {
  description = "Name of the Spacelift stack"
  value       = spacelift_stack.this.name
}

output "stack_url" {
  description = "URL to access the stack in Spacelift UI"
  value       = "https://crisistextline.app.spacelift.io/stack/${spacelift_stack.this.id}"
}

output "aws_integration_id" {
  description = "ID of the AWS integration (if created)"
  value       = var.aws_integration.enabled ? spacelift_aws_integration.this[0].id : null
}

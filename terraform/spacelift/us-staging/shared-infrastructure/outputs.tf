output "stack_id" {
  description = "ID of the created Spacelift stack"
  value       = spacelift_stack.shared_infrastructure.id
}

output "stack_name" {
  description = "Name of the created Spacelift stack"
  value       = spacelift_stack.shared_infrastructure.name
}

output "stack_url" {
  description = "URL to access the stack in Spacelift UI"
  value       = "https://crisistextline.app.spacelift.io/stack/${spacelift_stack.shared_infrastructure.id}"
}

output "aws_integration_id" {
  description = "ID of the AWS integration (if created)"
  value       = var.create_aws_integration ? spacelift_aws_integration.shared_infrastructure[0].id : null
}

output "dataeng_space_id" {
  description = "ID of the DataEng space"
  value       = data.spacelift_space.hermes.id
}

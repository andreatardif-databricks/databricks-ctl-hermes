output "stack_id" {
  description = "ID of the Spacelift stack"
  value       = spacelift_stack.convosim_api.id
}

output "stack_name" {
  description = "Name of the Spacelift stack"
  value       = spacelift_stack.convosim_api.name
}

output "stack_url" {
  description = "URL to the Spacelift stack"
  value       = "https://app.spacelift.io/stack/${spacelift_stack.convosim_api.id}"
}

output "aws_integration_id" {
  description = "ID of the AWS integration (if created)"
  value       = var.create_aws_integration ? spacelift_aws_integration.convosim_api[0].id : null
}

output "dataeng_space_id" {
  description = "ID of the DataEng Spacelift space"
  value       = data.spacelift_space.hermes.id
}

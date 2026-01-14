output "stack_id" {
  description = "ID of the created Spacelift stack"
  value       = spacelift_stack.datadog.id
}

output "stack_name" {
  description = "Name of the Spacelift stack"
  value       = spacelift_stack.datadog.name
}

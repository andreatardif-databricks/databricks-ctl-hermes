output "stack_id" {
  description = "ID of the created Spacelift stack"
  value       = module.datadog_stack.stack_id
}

output "stack_name" {
  description = "Name of the Spacelift stack"
  value       = module.datadog_stack.stack_name
}

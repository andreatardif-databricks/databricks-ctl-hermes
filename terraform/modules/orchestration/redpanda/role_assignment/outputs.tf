output "id" {
  description = "The ID of the role assignment (format: role_name:principal)"
  value       = redpanda_role_assignment.this.id
}

output "role_name" {
  description = "The name of the assigned role"
  value       = redpanda_role_assignment.this.role_name
}

output "principal" {
  description = "The principal assigned to the role"
  value       = redpanda_role_assignment.this.principal
}

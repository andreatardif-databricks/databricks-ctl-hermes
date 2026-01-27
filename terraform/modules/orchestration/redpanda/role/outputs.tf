output "id" {
  description = "The ID of the role"
  value       = redpanda_role.this.id
}

output "name" {
  description = "Name of the role"
  value       = redpanda_role.this.name
}

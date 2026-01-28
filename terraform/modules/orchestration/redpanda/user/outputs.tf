output "id" {
  description = "The ID of the user"
  value       = redpanda_user.this.id
}

output "name" {
  description = "Name of the user"
  value       = redpanda_user.this.name
}

output "mechanism" {
  description = "Authentication mechanism used"
  value       = redpanda_user.this.mechanism
}

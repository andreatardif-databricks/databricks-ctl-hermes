output "id" {
  description = "UUID of the resource group"
  value       = redpanda_resource_group.this.id
}

output "name" {
  description = "Name of the resource group"
  value       = redpanda_resource_group.this.name
}

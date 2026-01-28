output "id" {
  description = "The ID of the ACL"
  value       = redpanda_acl.this.id
}

output "resource_type" {
  description = "The type of the resource"
  value       = redpanda_acl.this.resource_type
}

output "resource_name" {
  description = "The name of the resource"
  value       = redpanda_acl.this.resource_name
}

output "principal" {
  description = "The principal this ACL applies to"
  value       = redpanda_acl.this.principal
}

output "operation" {
  description = "The operation type"
  value       = redpanda_acl.this.operation
}

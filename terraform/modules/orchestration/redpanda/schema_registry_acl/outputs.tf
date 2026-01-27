output "id" {
  description = "The ID of the Schema Registry ACL"
  value       = redpanda_schema_registry_acl.this.id
}

output "principal" {
  description = "The principal this ACL applies to"
  value       = redpanda_schema_registry_acl.this.principal
}

output "resource_type" {
  description = "The type of the resource"
  value       = redpanda_schema_registry_acl.this.resource_type
}

output "resource_name" {
  description = "The name of the resource"
  value       = redpanda_schema_registry_acl.this.resource_name
}

output "operation" {
  description = "The operation type"
  value       = redpanda_schema_registry_acl.this.operation
}

output "id" {
  description = "The unique identifier for the schema"
  value       = redpanda_schema.this.id
}

output "subject" {
  description = "The subject name for the schema"
  value       = redpanda_schema.this.subject
}

output "version" {
  description = "The version of the schema"
  value       = redpanda_schema.this.version
}

output "schema_type" {
  description = "The type of schema"
  value       = redpanda_schema.this.schema_type
}

output "compatibility" {
  description = "The compatibility level for the schema"
  value       = redpanda_schema.this.compatibility
}

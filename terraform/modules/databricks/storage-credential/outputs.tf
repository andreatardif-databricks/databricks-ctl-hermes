# ==============================================================================
# OUTPUTS
# ==============================================================================

output "id" {
  description = "The internal ID of the storage credential"
  value       = databricks_storage_credential.this.id
}

output "name" {
  description = "The name of the storage credential"
  value       = databricks_storage_credential.this.name
}

output "role_arn" {
  description = "The IAM role ARN used by the storage credential"
  value       = databricks_storage_credential.this.aws_iam_role[0].role_arn
}

output "owner" {
  description = "The owner of the storage credential"
  value       = databricks_storage_credential.this.owner
}

output "grants_applied" {
  description = "List of principals that have grants on this storage credential"
  value       = length(var.grants) > 0 ? keys(var.grants) : []
}

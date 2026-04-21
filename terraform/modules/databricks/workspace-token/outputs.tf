output "token_value" {
  description = "The Databricks PAT value. Store securely — this is the only time it is available."
  value       = databricks_token.this.token_value
  sensitive   = true
}

output "token_id" {
  description = "The ID of the Databricks token resource."
  value       = databricks_token.this.id
}

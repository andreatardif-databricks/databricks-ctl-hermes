# ==============================================================================
# SECRETS MANAGER MODULE - OUTPUTS
# ==============================================================================

output "secret_arns" {
  description = "List of Secrets Manager secret ARNs"
  value       = [for s in aws_secretsmanager_secret.this : s.arn]
}

output "secret_names" {
  description = "List of Secrets Manager secret names"
  value       = [for s in aws_secretsmanager_secret.this : s.name]
}

output "secrets_by_index" {
  description = "Map of secret ARNs by index (for dependency references)"
  value       = { for idx, s in aws_secretsmanager_secret.this : idx => s.arn }
}

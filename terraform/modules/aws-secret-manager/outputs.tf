# ==============================================================================
# AWS SECRETS MANAGER MODULE OUTPUTS
# ==============================================================================

output "secret_id" {
  description = "ID of the secret"
  value       = aws_secretsmanager_secret.this.id
}

output "secret_arn" {
  description = "ARN of the secret"
  value       = aws_secretsmanager_secret.this.arn
}

output "secret_name" {
  description = "Name of the secret"
  value       = aws_secretsmanager_secret.this.name
}

output "secret_version_id" {
  description = "Version ID of the secret"
  value       = var.ignore_secret_changes ? aws_secretsmanager_secret_version.this_ignore_changes[0].version_id : aws_secretsmanager_secret_version.this[0].version_id
}

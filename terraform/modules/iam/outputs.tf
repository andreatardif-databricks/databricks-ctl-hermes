# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS OUTPUTS
# ==============================================================================

output "chimera_db_access_role_arn" {
  description = "ARN of the role that can access chimera database"
  value       = aws_iam_role.chimera_db_access.arn
}

output "chimera_db_access_role_name" {
  description = "Name of the role that can access chimera database"
  value       = aws_iam_role.chimera_db_access.name
}

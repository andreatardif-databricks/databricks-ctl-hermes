output "estuary_cross_account_role_arn" {
  description = "ARN of the Estuary cross-account VPC endpoint access role"
  value       = aws_iam_role.estuary_cross_account_vpc_endpoint.arn
}

output "estuary_cross_account_role_name" {
  description = "Name of the Estuary cross-account VPC endpoint access role"
  value       = aws_iam_role.estuary_cross_account_vpc_endpoint.name
}

# ==============================================================================
# WEB IDENTITY FEDERATION OUTPUTS
# ==============================================================================

output "estuary_web_identity_role_arn" {
  description = "ARN of the Estuary web identity role"
  value       = aws_iam_role.estuary_web_identity.arn
}

output "estuary_web_identity_role_name" {
  description = "Name of the Estuary web identity role"
  value       = aws_iam_role.estuary_web_identity.name
}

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

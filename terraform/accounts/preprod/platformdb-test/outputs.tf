# ==============================================================================
# OUTPUTS
# ==============================================================================

# VPC
output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "vpc_cidr" {
  description = "VPC CIDR block"
  value       = var.vpc_cidr
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnet_ids
}

# VPC Peering
output "peering_connection_id" {
  description = "VPC peering connection ID to Redpanda"
  value       = module.redpanda_to_platformdb_peering.vpc_peering_connection_id
}

# KMS (needed for the manual snapshot copy step)
output "rds_kms_key_arn" {
  description = "KMS key ARN - use this for the snapshot copy re-encryption"
  value       = module.rds_kms_key.key_arn
}

output "rds_kms_key_id" {
  description = "KMS key ID"
  value       = module.rds_kms_key.key_id
}

# Aurora MySQL prerequisites
output "rds_security_group_id" {
  description = "Security group ID for Aurora MySQL"
  value       = module.aurora_mysql.security_group_id
}

output "rds_subnet_group_name" {
  description = "DB subnet group name"
  value       = module.aurora_mysql.db_subnet_group_name
}

output "rds_parameter_group_name" {
  description = "Cluster parameter group name"
  value       = module.aurora_mysql.cluster_parameter_group_name
}

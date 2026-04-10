# terraform/accounts/us-staging/shared-infrastructure/outputs.tf

# ==============================================================================
# VPC OUTPUTS
# ==============================================================================
# These outputs are used by Databricks workspace configuration

output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = module.vpc.vpc_cidr_block
}

output "private_subnet_ids" {
  description = "IDs of the private subnets (for Databricks clusters)"
  value       = module.vpc.private_subnet_ids
}

output "public_subnet_ids" {
  description = "IDs of the public subnets (for NAT Gateway)"
  value       = module.vpc.public_subnet_ids
}

output "nat_gateway_ids" {
  description = "IDs of the NAT Gateways"
  value       = module.vpc.nat_gateway_ids
}

output "private_route_table_ids" {
  description = "IDs of the private route tables"
  value       = module.vpc.private_route_table_ids
}

# Security group for VPC endpoints - can be referenced by workspace configs
output "vpc_endpoints_security_group_id" {
  description = "ID of the security group for VPC endpoints"
  value       = module.vpc.estuary_security_group_id
}

# ==============================================================================
# UNITY CATALOG STORAGE CREDENTIAL OUTPUTS
# ==============================================================================

output "uc_storage_credential_redpanda_preprod_stage_role_arn" {
  description = "ARN of the Unity Catalog storage credential role for preprod ctl-stage redpanda bucket"
  value       = module.uc_storage_credential_redpanda_preprod_stage.role_arn
  # arn:aws:iam::092841053073:role/databricks-uc-storage-credential-redpanda-preprod-stage
}

output "uc_storage_credential_redpanda_preprod_stage_role_name" {
  description = "Name of the Unity Catalog storage credential role for preprod ctl-stage redpanda bucket"
  value       = module.uc_storage_credential_redpanda_preprod_stage.role
}

# ==============================================================================
# UNITY CATALOG SERVICE CREDENTIAL OUTPUTS
# ==============================================================================

output "uc_service_credential_secrets_role_arn" {
  description = "ARN of the Unity Catalog service credential role for ctl-stage Secrets Manager access"
  value       = module.uc_service_credential_secrets.role_arn
}

# ==============================================================================
# RDS ADMIN SECRET OUTPUTS
# ==============================================================================

output "rds_admin_kms_key_arn" {
  description = "ARN of the KMS key used to encrypt RDS admin secrets"
  value       = module.rds_admin_kms_key.key_arn
}

output "rds_admin_secret_platform_db_dev_arn" {
  description = "ARN of the admin secret for platform-db-us-east-1-dev"
  value       = module.rds_admin_secret_platform_db_dev.secret_arn
}

output "rds_admin_secret_platform_db_stage_arn" {
  description = "ARN of the admin secret for platform-db-us-east-1-stage"
  value       = module.rds_admin_secret_platform_db_stage.secret_arn
}

# ==============================================================================
# REDPANDA CDC IAM OUTPUTS
# ==============================================================================

output "redpanda_platform_db_dev_cdc_iam_role_arn" {
  description = "ARN of the IAM role for Redpanda CDC RDS IAM auth to platform-db-dev"
  value       = module.redpanda_platform_db_dev_cdc_iam.role_arn
}

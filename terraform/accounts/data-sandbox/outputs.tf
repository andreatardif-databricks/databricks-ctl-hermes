# terraform/accounts/data-sandbox/outputs.tf
# Outputs for Chimera Cross-Account Database Access Infrastructure

# ==============================================================================
# VPC INFORMATION
# ==============================================================================

output "vpc_id" {
  description = "ID of the VPC created for chimera database access"
  value       = module.chimera_vpc.vpc_id
}

output "vpc_arn" {
  description = "ARN of the VPC"
  value       = module.chimera_vpc.vpc_arn
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = module.chimera_vpc.private_subnet_ids
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = module.chimera_vpc.public_subnet_ids
}

# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS
# ==============================================================================

output "chimera_db_access_role_arn" {
  description = "ARN of the role that can access chimera database"
  value       = module.chimera_iam.chimera_db_access_role_arn
}

output "chimera_db_access_role_name" {
  description = "Name of the role that can access chimera database"
  value       = module.chimera_iam.chimera_db_access_role_name
}

# ==============================================================================
# DATABASE CONNECTION INFORMATION
# ==============================================================================

output "chimera_connection_info" {
  description = "Information needed to connect to chimera database"
  value = {
    role_arn           = module.chimera_iam.chimera_db_access_role_arn
    external_id        = var.chimera_external_id
    database_endpoint  = var.chimera_db_endpoint
    database_name      = var.chimera_database_name
    database_user      = var.chimera_database_user
  }
  sensitive = true
}

# ==============================================================================
# USAGE GUIDE AND REFERENCES
# ==============================================================================

output "chimera_usage_guide" {
  description = "Instructions for using the chimera cross-account access"
  value = <<-EOT
To use this infrastructure for chimera database access:

1. Assume the IAM role:
   aws sts assume-role --role-arn ${module.chimera_iam.chimera_db_access_role_arn} --role-session-name chimera-db-session --external-id ${var.chimera_external_id}

2. Use the returned credentials to connect to the database:
   Database: ${var.chimera_db_endpoint}:5432/${var.chimera_database_name}
   User: ${var.chimera_database_user}
   
3. Database connection will be available through the private VPC subnets
   
For detailed documentation, see: docs/chimera-terraform-infrastructure.md
EOT
}

output "operations_reference" {
  description = "Reference information for operations and troubleshooting"
  value = {
    vpc_id              = module.chimera_vpc.vpc_id
    private_subnet_ids  = module.chimera_vpc.private_subnet_ids
    iam_role_arn       = module.chimera_iam.chimera_db_access_role_arn
    chimera_account_id = var.chimera_account_id
    database_endpoint  = var.chimera_db_endpoint
    environment        = var.environment
  }
}

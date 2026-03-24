# terraform/accounts/data-sandbox/outputs.tf
# Outputs for Chimera Cross-Account Database Access Infrastructure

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
    role_arn          = module.chimera_iam.chimera_db_access_role_arn
    external_id       = var.chimera_external_id
    database_endpoint = var.chimera_db_endpoint
    database_name     = var.chimera_database_name
    database_user     = var.chimera_database_user
  }
  sensitive = true
}

# ==============================================================================
# USAGE GUIDE AND REFERENCES
# ==============================================================================

output "chimera_usage_guide" {
  description = "Instructions for using the chimera cross-account access"
  value       = <<-EOT
To use this infrastructure for chimera database access:

1. Assume the IAM role:
   aws sts assume-role --role-arn ${module.chimera_iam.chimera_db_access_role_arn} --role-session-name chimera-db-session --external-id ${var.chimera_external_id}

2. Use the returned credentials to connect to the database:
   Database: ${var.chimera_db_endpoint}:5432/${var.chimera_database_name}
   User: ${var.chimera_database_user}
   
For detailed documentation, see: docs/chimera-terraform-infrastructure.md
EOT
}

output "operations_reference" {
  description = "Reference information for operations and troubleshooting"
  value = {
    iam_role_arn       = module.chimera_iam.chimera_db_access_role_arn
    chimera_account_id = var.chimera_account_id
    database_endpoint  = var.chimera_db_endpoint
    environment        = var.environment
  }
}

# REMOVED: estuary_setup_info, estuary_cross_account_* outputs (PR 1/2 - DATA-1903)
# Depended on estuary_vpc and estuary_iam modules which were removed.

# REMOVED: estuary data-plane integration outputs and VPC peering outputs (PR 1/2 - DATA-1903)
# estuary_storage and estuary_oidc outputs will be removed in follow-up PR 2/2.

# REMOVED: Chimera access test EC2 outputs (PR #1 of 3)

# REMOVED: chimera_dev_ingest_dry_run EC2 outputs (PR 2/3)

# ==============================================================================
# REDPANDA S3 INGESTION OUTPUTS
# ==============================================================================

output "redpanda_ingest_bucket_name" {
  description = "Name of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_name
}

output "redpanda_ingest_bucket_arn" {
  description = "ARN of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_arn
}

output "redpanda_ingest_bucket_id" {
  description = "ID of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_id
}

output "redpanda_ingest_bucket_region" {
  description = "AWS region where the Redpanda ingestion bucket is located"
  value       = module.redpanda_ingest_bucket.bucket_region
}

output "redpanda_s3_user_arn" {
  description = "ARN of the IAM user for Redpanda S3 access"
  value       = module.redpanda_s3_ingest_user.user_arn
}

output "redpanda_s3_user_name" {
  description = "Name of the IAM user for Redpanda S3 access"
  value       = module.redpanda_s3_ingest_user.user_name
}

output "redpanda_s3_access_key_id_secret_arn" {
  description = "ARN of the Secrets Manager secret containing the access key ID"
  value       = module.redpanda_s3_ingest_user.access_key_id_secret_arn
}

output "redpanda_s3_secret_access_key_secret_arn" {
  description = "ARN of the Secrets Manager secret containing the secret access key"
  value       = module.redpanda_s3_ingest_user.secret_access_key_secret_arn
}

output "redpanda_s3_access_key_id_secret_name" {
  description = "Name of the Secrets Manager secret containing the access key ID"
  value       = module.redpanda_s3_ingest_user.access_key_id_secret_name
}

output "redpanda_s3_secret_access_key_secret_name" {
  description = "Name of the Secrets Manager secret containing the secret access key"
  value       = module.redpanda_s3_ingest_user.secret_access_key_secret_name
}

# terraform/accounts/ctl-databricks/shared-infrastructure/outputs.tf

output "bucket_id" {
  description = "The name of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_id
}

output "bucket_arn" {
  description = "The ARN of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_arn
}

output "bucket_name" {
  description = "The name of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_name
}

output "bucket_region" {
  description = "The AWS region where the bucket is located"
  value       = module.redpanda_ingest_bucket.bucket_region
}

# ==============================================================================
# UNITY CATALOG STORAGE CREDENTIAL OUTPUTS
# ==============================================================================

output "uc_storage_credential_redpanda_role_arn" {
  description = "ARN of the Unity Catalog storage credential role for redpanda"
  value       = module.uc_storage_credential_redpanda.role_arn

  # This will be: arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda
}

output "uc_storage_credential_redpanda_role_name" {
  description = "Name of the Unity Catalog storage credential role for redpanda"
  value       = module.uc_storage_credential_redpanda.role
}

# ==============================================================================
# RESEARCH & IMPACT BACKUP STORAGE OUTPUTS
# ==============================================================================

output "research_impact_backup_bucket_name" {
  description = "The name of the Research & Impact backup S3 bucket"
  value       = module.research_impact_backup_bucket.bucket_name
}

output "research_impact_backup_bucket_arn" {
  description = "The ARN of the Research & Impact backup S3 bucket"
  value       = module.research_impact_backup_bucket.bucket_arn
}

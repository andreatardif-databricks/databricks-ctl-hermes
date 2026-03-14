# terraform/accounts/data-sandbox/outputs.tf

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

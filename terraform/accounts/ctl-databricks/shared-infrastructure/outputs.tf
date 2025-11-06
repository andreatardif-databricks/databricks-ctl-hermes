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

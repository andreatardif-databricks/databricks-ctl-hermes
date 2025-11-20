# terraform/accounts/ctl-databricks/research-impact-backup/outputs.tf

output "bucket_name" {
  description = "The name of the Research & Impact backup S3 bucket"
  value       = module.research_impact_backup_bucket.bucket_name
}

output "bucket_arn" {
  description = "The ARN of the Research & Impact backup S3 bucket"
  value       = module.research_impact_backup_bucket.bucket_arn
}

output "bucket_id" {
  description = "The ID of the Research & Impact backup S3 bucket"
  value       = module.research_impact_backup_bucket.bucket_id
}

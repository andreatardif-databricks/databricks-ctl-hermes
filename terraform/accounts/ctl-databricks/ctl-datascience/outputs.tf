# terraform/accounts/ctl-databricks/ctl-datascience/outputs.tf

output "bucket_name" {
  description = "The name of the Research & Impact backup S3 bucket"
  value       = module.research_impact_backup_s3_bucket.bucket_name
}

output "bucket_arn" {
  description = "The ARN of the Research & Impact backup S3 bucket"
  value       = module.research_impact_backup_s3_bucket.bucket_arn
}

output "bucket_id" {
  description = "The ID of the Research & Impact backup S3 bucket"
  value       = module.research_impact_backup_s3_bucket.bucket_id
}

output "instance_profile_role_name" {
  description = "The name of the IAM role associated with the Databricks instance profile"
  value       = local.instance_profile_role_name
}

output "iam_policy_arn" {
  description = "The ARN of the IAM policy for backup bucket access"
  value       = module.research_impact_backup_access_policy.arn
}

output "iam_policy_id" {
  description = "The ID of the IAM policy for backup bucket access"
  value       = module.research_impact_backup_access_policy.id
}

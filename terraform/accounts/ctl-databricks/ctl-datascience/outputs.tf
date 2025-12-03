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

output "instance_profile_role_name" {
  description = "The name of the IAM role associated with the Databricks instance profile"
  value       = local.instance_profile_role_name
}

output "iam_policy_id" {
  description = "The ID of the IAM policy attached to the instance profile role"
  value       = aws_iam_role_policy.databricks_backup_s3_access.id
}


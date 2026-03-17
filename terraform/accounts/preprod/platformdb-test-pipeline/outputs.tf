# ==============================================================================
# PLATFORMDB-TEST PIPELINE OUTPUTS
# ==============================================================================

output "pipeline_id" {
  description = "Pipeline ID"
  value       = module.redpanda_mysql_to_s3_pipeline.id
}

output "pipeline_name" {
  description = "Pipeline display name"
  value       = module.redpanda_mysql_to_s3_pipeline.display_name
}

output "pipeline_state" {
  description = "Pipeline current state"
  value       = module.redpanda_mysql_to_s3_pipeline.state
}

output "iam_user_name" {
  description = "IAM user name for S3 access"
  value       = module.redpanda_s3_pipeline_user.user_name
}

output "aws_access_key_id_secret_arn" {
  description = "AWS Secrets Manager ARN for access key ID"
  value       = module.redpanda_s3_pipeline_user.access_key_id_secret_arn
}

output "aws_secrets_manager_paths" {
  description = "AWS Secrets Manager paths for IAM credentials"
  value = {
    access_key_id     = module.redpanda_s3_pipeline_user.access_key_id_secret_arn
    secret_access_key = module.redpanda_s3_pipeline_user.secret_access_key_secret_arn
  }
}

output "s3_destination" {
  description = "S3 destination information"
  value = {
    bucket = var.redpanda_s3_bucket
    prefix = var.redpanda_s3_path_prefix
  }
}

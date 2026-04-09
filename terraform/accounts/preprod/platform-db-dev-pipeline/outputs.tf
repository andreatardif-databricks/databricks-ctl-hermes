output "pipeline_ids" {
  description = "Map of table name to Redpanda pipeline ID"
  value       = { for k, v in module.redpanda_mysql_to_s3_pipeline : k => v.pipeline_id }
}

output "pipeline_states" {
  description = "Map of table name to pipeline state"
  value       = { for k, v in module.redpanda_mysql_to_s3_pipeline : k => v.pipeline_state }
}

output "s3_destination" {
  description = "S3 destination path for CDC data"
  value       = "s3://${var.redpanda_s3_bucket}/${var.redpanda_s3_path_prefix}"
}

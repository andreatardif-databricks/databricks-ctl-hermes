# ==============================================================================
# US-STAGING PLATFORMDB PIPELINE OUTPUTS
# ==============================================================================
# S3 credentials are shared from ctl-stage (AWS_ACCESS_KEY_ID_CTL_STAGE).
# No IAM user is created by this pipeline.

output "s3_destination" {
  description = "S3 destination information"
  value = {
    bucket         = var.redpanda_s3_bucket
    prefix         = var.redpanda_s3_path_prefix
    vrd_prefix     = "${var.redpanda_s3_path_prefix}vrd/"
    non_vrd_prefix = "${var.redpanda_s3_path_prefix}non-vrd/"
  }
}

output "mysql_source" {
  description = "MySQL source information"
  value = {
    endpoint = var.mysql_aws_endpoint
    database = var.mysql_database
    iam_role = var.mysql_iam_role_arn
  }
}

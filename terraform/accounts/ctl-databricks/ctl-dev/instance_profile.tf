# ==============================================================================
# INGESTION INSTANCE PROFILES
# ==============================================================================
# Instance profiles for Databricks classic compute pipelines.
# Each profile grants read access to a specific S3 bucket in another account.

locals {
  ingestion_instance_profile_name = "${var.project}-${var.redpanda_s3_environment}-${var.workspace_name}-ingestion-instance-profile"
  redpanda_dev_bucket_name        = "${var.project}-${var.redpanda_s3_environment}-${var.aws_region}-${var.workspace_name}-redpanda-ingest-raw"
}

module "redpanda_instance_profile" {
  source = "../../../modules/databricks/instance-profile"

  name = local.ingestion_instance_profile_name

  s3_read_bucket_arns = [
    "arn:aws:s3:::${local.redpanda_dev_bucket_name}"
  ]

  tags = merge(var.common_tags, {
    Name    = local.ingestion_instance_profile_name
    Purpose = "databricks-classic-compute-s3-ingestion"
  })
}

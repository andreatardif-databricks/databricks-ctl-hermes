# ==============================================================================
# S3 BUCKETS FOR REDPANDA CDC PIPELINES
# ==============================================================================
# Dev and stage environments share the same Redpanda cluster but write to
# separate S3 buckets for data isolation

module "redpanda_dev_bucket" {
  source = "../../../modules/storage"

  bucket_name       = "${var.project_name}-${var.environment}-${var.aws_region}-${var.databricks_workspace_ctl_dev}-redpanda-ingest-raw"
  enable_versioning = false
  sse_algorithm     = "AES256"

  lifecycle_rules = []

  common_tags = var.common_tags
  bucket_tags = {
    Name        = "Redpanda Dev Ingest Bucket"
    Purpose     = "redpanda-cdc-dev"
    Project     = var.project_name
    Environment = var.environment
    Region      = var.aws_region
    workspace   = var.databricks_workspace_ctl_dev
  }
}

module "redpanda_stage_bucket" {
  source = "../../../modules/storage"

  bucket_name       = "${var.project_name}-${var.environment}-${var.aws_region}-${var.databricks_workspace_ctl_stage}-redpanda-ingest-raw"
  enable_versioning = false
  sse_algorithm     = "AES256"

  lifecycle_rules = []

  common_tags = var.common_tags
  bucket_tags = {
    Name        = "Redpanda Stage Ingest Bucket"
    Purpose     = "redpanda-cdc-stage"
    Project     = var.project_name
    Environment = var.environment
    Region      = var.aws_region
    workspace   = var.databricks_workspace_ctl_stage
  }
}

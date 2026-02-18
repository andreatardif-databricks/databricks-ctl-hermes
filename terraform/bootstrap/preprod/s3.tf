# ==============================================================================
# S3 BUCKET FOR TERRAFORM STATE
# ==============================================================================
# Uses the storage module for consistency across bootstraps.

module "terraform_state_bucket" {
  source = "../../modules/storage"

  bucket_name       = var.s3_bucket_name != null ? var.s3_bucket_name : "${var.project_name}-${var.environment}-terraform-state"
  enable_versioning = var.enable_s3_versioning
  sse_algorithm     = "AES256"

  lifecycle_rules = [
    for rule in var.s3_lifecycle_rules : {
      id      = rule.id
      enabled = rule.enabled
      noncurrent_version_expiration = {
        noncurrent_days = rule.noncurrent_version_expiration_days
      }
      expiration = null
      transition = null
      filter     = null
    }
  ]

  common_tags = local.common_tags
  bucket_tags = {
    Name    = "Terraform State Bucket"
    Purpose = "terraform-backend"
  }
}

# ==============================================================================
# S3 BUCKETS FOR REDPANDA CDC PIPELINES
# ==============================================================================
# Dev and stage environments share the same Redpanda cluster but write to
# separate S3 buckets for data isolation

module "redpanda_dev_bucket" {
  source = "../../modules/storage"

  bucket_name       = "${var.project_name}-${var.environment}-${var.aws_region}-${var.databricks_workspace_ctl_dev}-redpanda-ingest-raw"
  enable_versioning = false
  sse_algorithm     = "AES256"

  lifecycle_rules = []

  common_tags = local.common_tags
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
  source = "../../modules/storage"

  bucket_name       = "${var.project_name}-${var.environment}-${var.aws_region}-${var.databricks_workspace_ctl_stage}-redpanda-ingest-raw"
  enable_versioning = false
  sse_algorithm     = "AES256"

  lifecycle_rules = []

  common_tags = local.common_tags
  bucket_tags = {
    Name        = "Redpanda Stage Ingest Bucket"
    Purpose     = "redpanda-cdc-stage"
    Project     = var.project_name
    Environment = var.environment
    Region      = var.aws_region
    workspace   = var.databricks_workspace_ctl_stage
  }
}

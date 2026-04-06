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

  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowUnityCatalogListBucket"
        Effect = "Allow"
        Principal = {
          AWS = var.ctl_dev_uc_storage_credential_role_arn
        }
        Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
        Resource = "arn:aws:s3:::${var.project_name}-${var.environment}-${var.aws_region}-${var.databricks_workspace_ctl_dev}-redpanda-ingest-raw"
      },
      {
        Sid    = "AllowUnityCatalogReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = var.ctl_dev_uc_storage_credential_role_arn
        }
        Action   = ["s3:GetObject", "s3:GetObjectVersion"]
        Resource = "arn:aws:s3:::${var.project_name}-${var.environment}-${var.aws_region}-${var.databricks_workspace_ctl_dev}-redpanda-ingest-raw/*"
      }
    ]
  })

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

  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowUnityCatalogListBucket"
        Effect = "Allow"
        Principal = {
          AWS = var.ctl_stage_uc_storage_credential_role_arn
        }
        Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
        Resource = "arn:aws:s3:::${var.project_name}-${var.environment}-${var.aws_region}-${var.databricks_workspace_ctl_stage}-redpanda-ingest-raw"
      },
      {
        Sid    = "AllowUnityCatalogReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = var.ctl_stage_uc_storage_credential_role_arn
        }
        Action   = ["s3:GetObject", "s3:GetObjectVersion"]
        Resource = "arn:aws:s3:::${var.project_name}-${var.environment}-${var.aws_region}-${var.databricks_workspace_ctl_stage}-redpanda-ingest-raw/*"
      }
    ]
  })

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

# ------------------------------------------------------------------------------
# PLATFORMDB-TEST BUCKET
# ------------------------------------------------------------------------------
# Test bucket for MySQL CDC pipeline validation (DATA-1907).
# No Unity Catalog bucket policy yet -- will be added when Databricks
# downstream validation is done (DATA-1873 Step 4).

# ------------------------------------------------------------------------------
# US-STAGING PLATFORM DB BUCKET
# ------------------------------------------------------------------------------
# Dedicated bucket for MySQL CDC from Platform DB in us-staging (cross-account).
# No Unity Catalog bucket policy yet -- will be added when Databricks
# downstream is configured.

module "redpanda_us_staging_platformdb_bucket" {
  source = "../../../modules/storage"

  bucket_name       = "${var.project_name}-${var.environment}-${var.aws_region}-us-staging-platformdb-redpanda-ingest-raw"
  enable_versioning = false
  sse_algorithm     = "AES256"

  lifecycle_rules = []

  common_tags = var.common_tags
  bucket_tags = {
    Name        = "Redpanda US-Staging PlatformDB Ingest Bucket"
    Purpose     = "redpanda-cdc-us-staging-platformdb"
    Project     = var.project_name
    Environment = var.environment
    Region      = var.aws_region
    workspace   = "us-staging-platformdb"
  }
}

module "redpanda_platformdb_test_bucket" {
  source = "../../../modules/storage"

  bucket_name       = "${var.project_name}-${var.environment}-${var.aws_region}-platformdb-test-redpanda-ingest-raw"
  enable_versioning = false
  sse_algorithm     = "AES256"

  lifecycle_rules = []

  common_tags = var.common_tags
  bucket_tags = {
    Name        = "Redpanda PlatformDB Test Ingest Bucket"
    Purpose     = "redpanda-cdc-platformdb-test"
    Project     = var.project_name
    Environment = var.environment
    Region      = var.aws_region
    workspace   = "platformdb-test"
  }
}

# ==============================================================================
# S3 BUCKETS FOR REDPANDA CDC PIPELINES
# ==============================================================================

module "redpanda_prod_bucket" {
  source = "../../../modules/storage"

  bucket_name       = "${var.project_name}-${var.environment}-${var.aws_region}-${var.databricks_workspace_ctl_prod}-redpanda-ingest-raw"
  enable_versioning = false
  sse_algorithm     = "AES256"

  lifecycle_rules = []

  bucket_policy = var.ctl_prod_uc_storage_credential_role_arn != null ? jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowUnityCatalogListBucket"
        Effect = "Allow"
        Principal = {
          AWS = var.ctl_prod_uc_storage_credential_role_arn
        }
        Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
        Resource = "arn:aws:s3:::${var.project_name}-${var.environment}-${var.aws_region}-${var.databricks_workspace_ctl_prod}-redpanda-ingest-raw"
      },
      {
        Sid    = "AllowUnityCatalogReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = var.ctl_prod_uc_storage_credential_role_arn
        }
        Action   = ["s3:GetObject", "s3:GetObjectVersion"]
        Resource = "arn:aws:s3:::${var.project_name}-${var.environment}-${var.aws_region}-${var.databricks_workspace_ctl_prod}-redpanda-ingest-raw/*"
      }
    ]
  }) : null

  common_tags = var.common_tags
  bucket_tags = {
    Name        = "Redpanda Prod Ingest Bucket"
    Purpose     = "redpanda-cdc-prod"
    Project     = var.project_name
    Environment = var.environment
    Region      = var.aws_region
    workspace   = var.databricks_workspace_ctl_prod
  }
}

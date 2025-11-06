# terraform/accounts/ctl-databricks/shared-infrastructure/main.tf
# Shared infrastructure for ctl-databricks account

# Redpanda cross-account S3 bucket for data ingestion
module "redpanda_ingest_bucket" {
  source = "../../../modules/storage"

  bucket_name         = var.redpanda_bucket_name
  enable_versioning   = false  # Disabled per DMS best practice
  sse_algorithm       = "AES256"
  block_public_access = true

  # Cross-account bucket policy
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Grant Redpanda role access to list bucket and get location
      {
        Sid    = "AllowRedpandaListBucket"
        Effect = "Allow"
        Principal = {
          AWS = var.redpanda_role_arn
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_bucket_name}"
      },
      # Grant Redpanda role write access to objects
      {
        Sid    = "AllowRedpandaWriteObjects"
        Effect = "Allow"
        Principal = {
          AWS = var.redpanda_role_arn
        }
        Action = [
          "s3:PutObject",
          "s3:PutObjectTagging",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_bucket_name}/*"
      },
      # Grant Databricks instance profile read access
      {
        Sid    = "AllowDatabricksListBucket"
        Effect = "Allow"
        Principal = {
          AWS = var.databricks_instance_profile_arn
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_bucket_name}"
      },
      # Grant Databricks instance profile read access to objects
      {
        Sid    = "AllowDatabricksReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = var.databricks_instance_profile_arn
        }
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_bucket_name}/*"
      }
    ]
  })

  common_tags = var.common_tags
  bucket_tags = {
    Name          = "Redpanda Ingest Raw Bucket"
    Purpose       = "redpanda-cross-account-ingestion"
    SourceAccount = var.data_sandbox_account_id
  }
}

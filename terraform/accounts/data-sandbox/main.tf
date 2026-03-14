# ==============================================================================
# REDPANDA S3 INGESTION INFRASTRUCTURE
# ==============================================================================

# IAM user for Redpanda S3 access
# Access keys are automatically stored in AWS Secrets Manager
module "redpanda_s3_ingest_user" {
  source = "../../modules/iam/user"

  name = "redpanda-s3-ingest"
  path = "/service-accounts/"

  # Inline policy for S3 access
  inline_policies = {
    s3-access = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect = "Allow"
          Action = [
            "s3:ListBucket",
            "s3:GetBucketLocation"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw"
        },
        {
          Effect = "Allow"
          Action = [
            "s3:PutObject",
            "s3:PutObjectTagging",
            "s3:DeleteObject",
            "s3:GetObject"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
        }
      ]
    })
  }

  # Secrets configuration
  secret_path                    = "redpanda"
  secret_recovery_window_in_days = 7

  tags = merge(var.common_tags, {
    Name    = "redpanda-s3-ingest"
    Purpose = "redpanda-s3-access"
    Project = "redpanda"
  })
}

# S3 bucket for Redpanda data ingestion with cross-account read access
# for external contractors Databricks workspace
module "redpanda_ingest_bucket" {
  source = "../../modules/storage"

  bucket_name         = "redpanda-ingest-raw"
  enable_versioning   = false # Match DMS pattern
  sse_algorithm       = "AES256"
  block_public_access = true

  # Bucket policy with cross-account read access for external contractors and Unity Catalog
  # Note: Redpanda write access is granted via IAM role inline policy, not bucket policy
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Allow external contractors instance profile to list bucket (cross-account)
      {
        Sid    = "AllowExternalContractorsListBucket"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/ctl-external-contractors-us-east-1-limited-access"
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw"
      },
      # Allow external contractors instance profile to read objects (cross-account)
      {
        Sid    = "AllowExternalContractorsReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/ctl-external-contractors-us-east-1-limited-access"
        }
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
      },
      # Allow Unity Catalog storage credential role to list bucket (cross-account)
      {
        Sid    = "AllowUnityCatalogListBucket"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda"
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw"
      },
      # Allow Unity Catalog storage credential role to read objects (cross-account)
      {
        Sid    = "AllowUnityCatalogReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda"
        }
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
      }
    ]
  })

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-data-ingestion"
    Project = "redpanda"
  })

  bucket_tags = {
    Name        = "Redpanda Ingest Raw Bucket"
    Description = "S3 bucket for Redpanda data ingestion from data-sandbox account"
  }
}

# terraform/accounts/ctl-databricks/research-impact-backup/main.tf
# Research & Impact team workspace backup infrastructure

# Extract role name from instance profile ARN
locals {
  instance_profile_role_name = element(split("/", var.databricks_instance_profile_arn), length(split("/", var.databricks_instance_profile_arn)) - 1)
}

# S3 bucket for weekly backups of Research & Impact team workspace
module "research_impact_backup_bucket" {
  source = "../../../modules/storage"

  bucket_name         = var.bucket_name
  enable_versioning   = true
  sse_algorithm       = "AES256"
  block_public_access = true

  # Lifecycle policy for automated data retention management
  lifecycle_rules = [
    {
      id      = "transition-to-glacier-and-expire"
      enabled = true
      expiration = {
        days = 365
      }
      transition = [
        {
          days          = 90
          storage_class = "GLACIER"
        }
      ]
      filter = {
        prefix = ""
      }
      noncurrent_version_expiration = null
    }
  ]

  # Bucket policy for Databricks write access
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Enforce HTTPS-only access
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          "arn:aws:s3:::${var.bucket_name}",
          "arn:aws:s3:::${var.bucket_name}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
      # Allow Databricks instance profile to write backups
      {
        Sid    = "AllowDatabricksBackupWrite"
        Effect = "Allow"
        Principal = {
          AWS = var.databricks_instance_profile_arn
        }
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation",
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = [
          "arn:aws:s3:::${var.bucket_name}",
          "arn:aws:s3:::${var.bucket_name}/*"
        ]
      }
    ]
  })

  common_tags = var.common_tags
  bucket_tags = {
    Name    = "Research and Impact Workspace Backup"
    Purpose = "databricks-workspace-backup"
    Team    = "research-impact"
  }
}

# IAM inline policy for Databricks instance profile role
locals {
  research_impact_backup_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowS3BucketAccess"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = module.research_impact_backup_bucket.bucket_arn
      },
      {
        Sid    = "AllowS3ObjectAccess"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:PutObjectAcl"
        ]
        Resource = "${module.research_impact_backup_bucket.bucket_arn}/*"
      }
    ]
  })
}

# Attach inline policy to Databricks role
resource "aws_iam_role_policy" "inline" {
  name   = "research-impact-backup-s3-access"
  role   = local.instance_profile_role_name
  policy = local.research_impact_backup_policy
}


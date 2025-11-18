# terraform/accounts/ctl-databricks/shared-infrastructure/main.tf
# Shared infrastructure for ctl-databricks account

# ==============================================================================
# DEPRECATED: Redpanda cross-account S3 bucket - SCHEDULED FOR DECOMMISSION
# ==============================================================================
# This bucket is being replaced by the bucket in the data-sandbox account.
# The lifecycle policy below will automatically delete objects after 90 days
# to facilitate clean migration. Once Redpanda is fully migrated and all
# data has been processed, this entire module block and lifecycle config
# should be removed.
#
# Migration Status: DEPRECATED - Redpanda now writes to data-sandbox bucket
# Decommission Date: TBD (after 90-day data retention period)
# ==============================================================================

# Redpanda cross-account S3 bucket for data ingestion
module "redpanda_ingest_bucket" {
  source = "../../../modules/storage"

  bucket_name         = var.redpanda_bucket_name
  enable_versioning   = false # Disabled per DMS best practice
  sse_algorithm       = "AES256"
  block_public_access = true

  # Lifecycle policy to auto-delete old data after 90 days
  # This ensures we don't accumulate stale data in the deprecated bucket
  lifecycle_rules = [
    {
      id      = "expire-old-redpanda-data"
      enabled = true
      expiration = {
        days = 90
      }
      filter = {
        prefix = ""
      }
      transition                    = null
      noncurrent_version_expiration = null
    }
  ]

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

# ==============================================================================
# UNITY CATALOG STORAGE CREDENTIAL IAM ROLES
# ==============================================================================
# IAM roles that Unity Catalog Master Role assumes for cross-account S3 access

# Storage Credential Role: Redpanda Cross-Account S3 Access
module "uc_storage_credential_redpanda" {
  source = "../../../modules/iam/role"

  name = "databricks-uc-storage-credential-redpanda"

  # Custom trust policy for Unity Catalog Master Role with ExternalId condition
  # Unity Catalog requires the role to be self-assuming for credential validation
  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          # Databricks Unity Catalog Master Role (us-east-1)
          AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            # External ID is your Databricks account ID
            "sts:ExternalId" = var.databricks_account_id
          }
        }
      },
      {
        # Allow the role to assume itself (required by Unity Catalog for validation)
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  # Inline policy: Direct S3 read access to redpanda bucket in data-sandbox
  # NOTE: Unity Catalog storage credentials do NOT support role chaining.
  # The role must have direct S3 permissions, not just AssumeRole permissions.
  inline_policies = {
    redpanda-s3-read-access = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid    = "ListRedpandaBucket"
          Effect = "Allow"
          Action = [
            "s3:ListBucket",
            "s3:GetBucketLocation"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw"
        },
        {
          Sid    = "ReadRedpandaObjects"
          Effect = "Allow"
          Action = [
            "s3:GetObject",
            "s3:GetObjectVersion"
          ]
          Resource = "arn:aws:s3:::redpanda-ingest-raw/*"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = "databricks-uc-storage-credential-redpanda"
    Purpose = "unity-catalog-storage-credential"
    Project = "redpanda"
  })
}

# ==============================================================================
# RESEARCH & IMPACT BACKUP STORAGE
# ==============================================================================
# S3 bucket for weekly backups of Research & Impact team workspace

module "research_impact_backup_bucket" {
  source = "../../../modules/storage"

  bucket_name         = "research-impact-files-backup"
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

  # Bucket policy for Databricks write access and admin read access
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
          "arn:aws:s3:::research-impact-files-backup",
          "arn:aws:s3:::research-impact-files-backup/*"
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
          "arn:aws:s3:::research-impact-files-backup",
          "arn:aws:s3:::research-impact-files-backup/*"
        ]
      },
      # Allow admin roles read-only access
      {
        Sid    = "AllowAdminRead"
        Effect = "Allow"
        Principal = {
          AWS = var.admin_role_arns
        }
        Action = [
          "s3:ListBucket",
          "s3:GetObject",
          "s3:GetBucketLocation"
        ]
        Resource = [
          "arn:aws:s3:::research-impact-files-backup",
          "arn:aws:s3:::research-impact-files-backup/*"
        ]
      }
    ]
  })

  common_tags = var.common_tags
  bucket_tags = {
    Name    = "Research & Impact Workspace Backup"
    Purpose = "databricks-workspace-backup"
    Team    = "research-impact"
  }
}

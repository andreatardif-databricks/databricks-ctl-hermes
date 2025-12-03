# terraform/accounts/ctl-databricks/research-impact-backup/main.tf
# Research & Impact team workspace backup infrastructure

# Extract role name from instance profile ARN
locals {
  instance_profile_role_name = element(split("/", var.databricks_instance_profile_arn), length(split("/", var.databricks_instance_profile_arn)) - 1)
}

# Prevent bucket recreation - update state mapping only
moved {
  from = module.backup_s3_bucket
  to   = module.research_impact_backup_s3_bucket
}

# S3 bucket for weekly backups of Research & Impact team workspace
module "research_impact_backup_s3_bucket" {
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

  # Bucket policy to enforce secure transport only
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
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

# IAM policy defining permissions for Research & Impact backup bucket access
module "research_impact_backup_access_policy" {
  source = "../../../modules/iam/policy"

  name        = "research-impact-backup-s3-access"
  description = "Grants access to Research & Impact workspace backup S3 bucket"
  path        = "/databricks/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowS3BucketAccess"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = module.research_impact_backup_s3_bucket.bucket_arn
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
        Resource = "${module.research_impact_backup_s3_bucket.bucket_arn}/*"
      }
    ]
  })

  tags = merge(
    var.common_tags,
    {
      Name    = "research-impact-backup-s3-access"
      Purpose = "databricks-backup-access"
    }
  )
}

# Attach backup access policy to Databricks instance profile role
module "attach_backup_policy_to_databricks_role" {
  source = "../../../modules/iam/role"

  create_role        = false
  existing_role_name = local.instance_profile_role_name
  policy_arns = {
    backup_s3_access = module.research_impact_backup_access_policy.arn
  }
}

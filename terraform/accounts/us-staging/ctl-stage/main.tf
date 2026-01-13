# terraform/accounts/us-staging/ctl-stage/main.tf
# AWS resources for ctl-stage Databricks workspace

# ==============================================================================
# RANDOM SUFFIX FOR BUCKET NAMING
# ==============================================================================
# Follows the terraform-root-modules pattern: {prefix}-{random_6chars}

resource "random_string" "bucket_suffix" {
  length  = 6
  special = false
  upper   = false
}

# ==============================================================================
# S3 BUCKET - WORKSPACE ROOT STORAGE
# ==============================================================================
# This bucket stores the workspace's root DBFS data

resource "aws_s3_bucket" "workspace_root" {
  bucket = "${var.workspace_root_bucket_prefix}-${random_string.bucket_suffix.result}"

  tags = merge(var.common_tags, {
    Name    = "${var.workspace_root_bucket_prefix}-${random_string.bucket_suffix.result}"
    Purpose = "databricks-workspace-root"
  })
}

resource "aws_s3_bucket_versioning" "workspace_root" {
  bucket = aws_s3_bucket.workspace_root.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "workspace_root" {
  bucket = aws_s3_bucket.workspace_root.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "workspace_root" {
  bucket = aws_s3_bucket.workspace_root.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Bucket policy to allow Databricks access
resource "aws_s3_bucket_policy" "workspace_root" {
  bucket = aws_s3_bucket.workspace_root.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DatabricksRootBucketAccess"
        Effect = "Allow"
        Principal = {
          AWS = aws_iam_role.databricks_cross_account.arn
        }
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion",
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = [
          aws_s3_bucket.workspace_root.arn,
          "${aws_s3_bucket.workspace_root.arn}/*"
        ]
      }
    ]
  })
}

# ==============================================================================
# IAM ROLE - DATABRICKS CROSS-ACCOUNT
# ==============================================================================
# This role is assumed by Databricks control plane to manage resources

resource "aws_iam_role" "databricks_cross_account" {
  name               = "${local.resource_prefix}-databricks-crossaccount"
  assume_role_policy = data.databricks_aws_assume_role_policy.this.json

  tags = merge(var.common_tags, {
    Name    = "${local.resource_prefix}-databricks-crossaccount"
    Purpose = "databricks-control-plane-access"
  })
}

resource "aws_iam_role_policy" "databricks_cross_account" {
  name   = "${local.resource_prefix}-databricks-crossaccount-policy"
  role   = aws_iam_role.databricks_cross_account.id
  policy = data.databricks_aws_crossaccount_policy.this.json
}

# ==============================================================================
# SECURITY GROUP - DATABRICKS WORKSPACE
# ==============================================================================
# Security group for Databricks cluster nodes

resource "aws_security_group" "databricks" {
  name_prefix = "${local.resource_prefix}-databricks-"
  vpc_id      = local.vpc_id
  description = "Security group for Databricks workspace clusters"

  # Self-reference for cluster-to-cluster communication
  ingress {
    description = "Allow all internal cluster traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    self        = true
  }

  # Outbound traffic
  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.common_tags, {
    Name = "${local.resource_prefix}-databricks-sg"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# ==============================================================================
# IAM ROLE - UNITY CATALOG ACCESS
# ==============================================================================
# This role is assumed by Unity Catalog to access S3 data buckets
# The role is created in us-staging but the storage credential is registered
# in the ctl-databricks account's Unity Catalog metastore

resource "aws_iam_role" "unity_catalog_access" {
  name = "${local.resource_prefix}-unity-catalog-access"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          # Unity Catalog's AWS account for us-east-1
          AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.databricks_account_id
          }
        }
      },
      {
        # Self-assume for credential regeneration (required by Unity Catalog)
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${var.us_staging_account_id}:root"
        }
        Action = "sts:AssumeRole"
        Condition = {
          ArnEquals = {
            "aws:PrincipalArn" = "arn:aws:iam::${var.us_staging_account_id}:role/${local.resource_prefix}-unity-catalog-access"
          }
        }
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${local.resource_prefix}-unity-catalog-access"
    Purpose = "unity-catalog-storage-credential"
  })
}

# Unity Catalog S3 access policy (will be extended in Phase 4 when data buckets are created)
resource "aws_iam_role_policy" "unity_catalog_s3_access" {
  name = "${local.resource_prefix}-unity-catalog-s3-access"
  role = aws_iam_role.unity_catalog_access.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowSelfAssume"
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = aws_iam_role.unity_catalog_access.arn
      }
      # Additional S3 permissions will be added when data buckets are created
    ]
  })
}

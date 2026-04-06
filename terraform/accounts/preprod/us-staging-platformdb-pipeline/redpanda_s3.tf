# ==============================================================================
# IAM USER + S3 ACCESS POLICY FOR REDPANDA CONNECT
# ==============================================================================
# Redpanda Connect requires static AWS credentials (not role assumption) for
# S3 writes. This creates a dedicated IAM user with access keys stored in
# Secrets Manager, and a scoped S3 policy for the CDC output bucket.

locals {
  pipeline_name_prefix = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}"
  checkpoint_keys      = toset([for t in var.mysql_tables : "${var.mysql_database}_${t}"])
}

# ------------------------------------------------------------------------------
# IAM USER FOR S3 ACCESS (shared across all pipelines in this workspace)
# ------------------------------------------------------------------------------

module "redpanda_s3_pipeline_user" {
  source = "../../../modules/iam/user"

  name = "${local.pipeline_name_prefix}-redpanda-s3-pipeline"

  policy_arns = {
    s3_access = module.redpanda_s3_access_policy.arn
  }

  secret_path = "redpanda/iam-users"
}

# ------------------------------------------------------------------------------
# IAM POLICY FOR S3 ACCESS
# ------------------------------------------------------------------------------

module "redpanda_s3_access_policy" {
  source = "../../../modules/iam/policy"

  name        = "${local.pipeline_name_prefix}-redpanda-s3-access"
  description = "Allow Redpanda ${var.workspace} pipelines to write CDC data to S3"
  path        = "/service-policies/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ListBucket"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}"
      },
      {
        Sid    = "ReadWriteObjects"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}/${var.redpanda_s3_path_prefix}*"
      },
      {
        Sid    = "CheckpointCache"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = [for key in local.checkpoint_keys : "arn:aws:s3:::${var.redpanda_s3_bucket}/${key}"]
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${local.pipeline_name_prefix}-redpanda-s3-access-policy"
    Purpose = "redpanda-cdc-s3-write"
  })
}

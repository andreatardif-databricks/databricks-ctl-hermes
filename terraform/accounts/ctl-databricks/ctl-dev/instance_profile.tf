# ==============================================================================
# INGESTION INSTANCE PROFILE
# ==============================================================================
# IAM role + instance profile for Databricks classic compute pipelines
# that read from the preprod S3 redpanda ingest bucket (cross-account access)

locals {
  ingestion_instance_profile_name = "${var.project}-${var.redpanda_s3_environment}-${var.workspace_name}-ingestion-instance-profile"
  redpanda_dev_bucket_name        = "${var.project}-${var.redpanda_s3_environment}-${var.aws_region}-${var.workspace_name}-redpanda-ingest-raw"
}

module "ingestion_instance_profile" {
  source = "../../../modules/iam/role"

  name             = local.ingestion_instance_profile_name
  instance_profile = true

  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "ec2.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })

  inline_policies = {
    redpanda-s3-read = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid    = "ListBucket"
          Effect = "Allow"
          Action = [
            "s3:ListBucket",
            "s3:GetBucketLocation"
          ]
          Resource = "arn:aws:s3:::${local.redpanda_dev_bucket_name}"
        },
        {
          Sid    = "ReadObjects"
          Effect = "Allow"
          Action = [
            "s3:GetObject",
            "s3:GetObjectVersion"
          ]
          Resource = "arn:aws:s3:::${local.redpanda_dev_bucket_name}/*"
        }
      ]
    })
  }

  tags = merge(var.common_tags, {
    Name    = local.ingestion_instance_profile_name
    Purpose = "databricks-classic-compute-s3-ingestion"
  })
}

# Register the instance profile with Databricks so it can be selected
# in cluster/pipeline configurations under Admin Settings > Instance Profiles
resource "databricks_instance_profile" "ingestion" {
  instance_profile_arn     = module.ingestion_instance_profile.instance_profile_arn
  is_meta_instance_profile = false
}

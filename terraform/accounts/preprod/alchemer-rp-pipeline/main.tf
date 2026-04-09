# ==============================================================================
# ALCHEMER REDPANDA PIPELINE - API to S3
# ==============================================================================

# ------------------------------------------------------------------------------
# IAM USER FOR S3 ACCESS
# ------------------------------------------------------------------------------

module "alchemer_s3_pipeline_user" {
  source = "../../../modules/iam/user"

  name = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}-alchemer-s3-pipeline"

  policy_arns = {
    s3_access = module.alchemer_s3_access_policy.arn
  }

  secret_path = "redpanda/iam-users"
}

# ------------------------------------------------------------------------------
# IAM POLICY FOR S3 ACCESS
# ------------------------------------------------------------------------------

module "alchemer_s3_access_policy" {
  source = "../../../modules/iam/policy"

  name        = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}-alchemer-s3-access"
  description = "Allow Redpanda ${var.workspace} Alchemer pipeline to write data to S3"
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
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}/${var.redpanda_s3_path_prefix}alchemer/*"
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}-alchemer-s3-access-policy"
    Purpose = "alchemer-s3-write"
  })
}

# ------------------------------------------------------------------------------
# PIPELINE
# ------------------------------------------------------------------------------

module "alchemer_to_s3_pipeline" {
  source = "../../../modules/orchestration/redpanda/pipeline"

  display_name    = var.redpanda_pipeline_name
  description     = "Alchemer API to S3 pipeline (${var.workspace} environment)"
  cluster_api_url = local.redpanda_cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  config_yaml = templatefile("${path.module}/../../../modules/orchestration/redpanda/templates/alchemer_cdc_to_s3.yaml", {
    s3_bucket                          = var.redpanda_s3_bucket
    s3_path_prefix                     = var.redpanda_s3_path_prefix
    s3_region                          = var.aws_region
    aws_key_id_secret_ref              = "$${secrets.${var.redpanda_s3_access_key_id_secret_name}}"
    aws_secret_key_secret_ref          = "$${secrets.${var.redpanda_s3_secret_access_key_secret_name}}"
    alchemer_api_key_id_secret_ref     = "$${secrets.${var.alchemer_api_key_id_secret_name}}"
    alchemer_api_key_secret_secret_ref = "$${secrets.${var.alchemer_api_key_secret_secret_name}}"
  })

  resources = {
    memory_shares = var.redpanda_pipeline_memory
    cpu_shares    = var.redpanda_pipeline_cpu
  }

  tags = merge(var.common_tags, {
    Source      = "alchemer-api"
    Destination = "s3"
    Pipeline    = "api-ingest"
  })

  timeouts = {
    create = "10m"
    update = "10m"
    delete = "5m"
  }

  depends_on = [
    module.alchemer_s3_pipeline_user
  ]
}

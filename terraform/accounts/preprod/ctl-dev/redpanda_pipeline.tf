# ==============================================================================
# REDPANDA DEV PIPELINE - PostgreSQL CDC to S3
# ==============================================================================
# This configuration creates the dev CDC pipeline using the shared preprod cluster

# ------------------------------------------------------------------------------
# IAM USER FOR S3 ACCESS
# ------------------------------------------------------------------------------
# Creates IAM user with access keys for Redpanda Connect S3 access
# (Redpanda Connect cannot use IAM role assumption - requires access keys)

module "redpanda_s3_pipeline_user" {
  source = "../../../modules/iam/user"

  name = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}-redpanda-s3-pipeline"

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

  name        = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}-redpanda-s3-access"
  description = "Allow Redpanda ${var.workspace} pipeline to write CDC data to S3"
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
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}-redpanda-s3-access-policy"
    Purpose = "redpanda-cdc-s3-write"
  })
}

# ------------------------------------------------------------------------------
# IAM CREDENTIALS FOR PIPELINE
# ------------------------------------------------------------------------------
# Note: AWS access keys are stored in AWS Secrets Manager via the IAM user module.
# The pipeline will reference these credentials via environment variables:
# - AWS_ACCESS_KEY_ID
# - AWS_SECRET_ACCESS_KEY
# These are injected into the pipeline at runtime from Secrets Manager.

# ------------------------------------------------------------------------------
# PIPELINE
# ------------------------------------------------------------------------------

module "redpanda_postgres_to_s3_pipeline" {
  source = "../../../modules/orchestration/redpanda/pipeline"

  display_name    = var.redpanda_pipeline_name
  description     = "Chimera PostgreSQL CDC to S3 pipeline (${var.workspace} environment)"
  cluster_api_url = local.redpanda_cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  config_yaml = templatefile("${path.module}/templates/postgres_cdc_to_s3.yaml", {
    # PostgreSQL configuration
    postgres_dsn           = var.postgres_dsn
    postgres_tables        = jsonencode(var.postgres_tables)
    postgres_slot_name     = var.postgres_slot_name
    postgres_publication   = var.postgres_publication_name
    postgres_snapshot_mode = var.postgres_snapshot_mode
    postgres_use_iam_auth  = var.postgres_use_iam_auth
    postgres_aws_region    = var.aws_region
    environment            = var.environment

    # Pipeline metadata
    redpanda_pipeline_name = var.redpanda_pipeline_name

    # S3 configuration
    s3_bucket          = var.redpanda_s3_bucket
    s3_region          = var.aws_region
    s3_path_prefix     = var.redpanda_s3_path_prefix
    s3_batching_count  = var.redpanda_s3_batching_count
    s3_batching_period = var.redpanda_s3_batching_period
    s3_batching_size   = var.redpanda_s3_batching_size
  })

  resources = {
    memory_shares = var.redpanda_pipeline_memory
    cpu_shares    = var.redpanda_pipeline_cpu
  }

  tags = merge(var.common_tags, {
    Source      = "postgresql-chimera"
    Destination = "s3"
    Pipeline    = "cdc"
  })

  timeouts = {
    create = "10m"
    update = "10m"
    delete = "5m"
  }

  depends_on = [
    module.redpanda_s3_pipeline_user
  ]
}

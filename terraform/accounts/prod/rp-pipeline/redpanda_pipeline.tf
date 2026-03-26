# ==============================================================================
# REDPANDA PROD PIPELINES - PostgreSQL CDC to S3 (one per table)
# ==============================================================================
# Each Chimera table gets a dedicated pipeline with its own replication slot.
# Adding a table to var.postgres_tables automatically creates a new pipeline.

locals {
  pipeline_name_prefix = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}"
}

# ------------------------------------------------------------------------------
# IAM USER FOR S3 ACCESS (shared across all pipelines)
# ------------------------------------------------------------------------------
# Creates IAM user with access keys for Redpanda Connect S3 access
# (Redpanda Connect cannot use IAM role assumption - requires access keys)

module "redpanda_s3_pipeline_user" {
  source = "../../../modules/iam/user"

  name = "${local.pipeline_name_prefix}-redpanda-s3-pipeline"

  policy_arns = {
    s3_access = module.redpanda_s3_access_policy.arn
  }

  secret_path = "redpanda/iam-users"
}

# ------------------------------------------------------------------------------
# IAM POLICY FOR S3 ACCESS (shared across all pipelines)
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
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${local.pipeline_name_prefix}-redpanda-s3-access-policy"
    Purpose = "redpanda-cdc-s3-write"
  })
}

# ------------------------------------------------------------------------------
# PIPELINES (one per table)
# ------------------------------------------------------------------------------

module "redpanda_postgres_to_s3_pipeline" {
  source   = "../../../modules/orchestration/redpanda/pipeline"
  for_each = toset(var.postgres_tables)

  display_name    = "${local.pipeline_name_prefix}-cdc-${each.key}"
  description     = "Chimera PostgreSQL CDC pipeline for public.${each.key} (${var.workspace})"
  cluster_api_url = local.redpanda_cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  config_yaml = templatefile("${path.module}/../../../modules/orchestration/redpanda/templates/postgres_cdc_to_s3.yaml", {
    postgres_dsn_secret_ref      = "$${secrets.POSTGRES_DSN_CTL_PROD}"
    aws_key_id_secret_ref        = "$${secrets.AWS_ACCESS_KEY_ID_CTL_PROD}"
    aws_secret_key_secret_ref    = "$${secrets.AWS_SECRET_ACCESS_KEY_CTL_PROD}"
    postgres_aws_endpoint        = var.postgres_aws_endpoint
    postgres_iam_role_arn        = var.postgres_iam_role_arn
    postgres_tables              = jsonencode([each.key])
    postgres_slot_name           = "${var.postgres_slot_name_prefix}_${each.key}"
    s3_bucket                    = var.redpanda_s3_bucket
    s3_path_prefix               = var.redpanda_s3_path_prefix
    s3_region                    = var.aws_region
    s3_batching_count            = var.redpanda_s3_batching_count
    s3_batching_period           = var.redpanda_s3_batching_period
    s3_batching_byte_size        = var.redpanda_s3_batching_byte_size
    snapshot_batch_size          = var.redpanda_snapshot_batch_size
    checkpoint_limit             = var.redpanda_checkpoint_limit
    max_parallel_snapshot_tables = 1
  })

  resources = {
    memory_shares = var.redpanda_pipeline_memory
    cpu_shares    = var.redpanda_pipeline_cpu
  }

  tags = merge(var.common_tags, {
    Source      = "postgresql-chimera"
    Destination = "s3"
    Pipeline    = "cdc"
    Table       = each.key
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

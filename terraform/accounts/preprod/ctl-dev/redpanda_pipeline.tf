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
        # ctl-dev* covers ctl-dev-cdc/ (this pipeline), ctl-dev/platformdb-test/ and ctl-dev/platform-db-dev/ (pipelines reusing this IAM user)
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}/ctl-dev*"
      },
      {
        # Checkpoint cache keys for platformdb-test pipelines, which reuse this IAM user.
        # Keys are written at the bucket root as "ctl_from_prod_<table>" by Redpanda Connect.
        Sid    = "CheckpointCachePlatformdbTest"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::${var.redpanda_s3_bucket}/ctl_from_prod_*"
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}-redpanda-s3-access-policy"
    Purpose = "redpanda-cdc-s3-write"
  })
}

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

  config_yaml = templatefile("${path.module}/../../../modules/orchestration/redpanda/templates/postgres_cdc_to_s3.yaml", {
    postgres_dsn_secret_ref      = "$${secrets.POSTGRES_DSN_CTL_DEV}"
    aws_key_id_secret_ref        = "$${secrets.AWS_ACCESS_KEY_ID_CTL_DEV}"
    aws_secret_key_secret_ref    = "$${secrets.AWS_SECRET_ACCESS_KEY_CTL_DEV}"
    postgres_aws_endpoint        = var.postgres_aws_endpoint
    postgres_iam_role_arn        = var.postgres_iam_role_arn
    postgres_tables              = jsonencode(var.postgres_tables)
    postgres_slot_name           = var.postgres_slot_name
    s3_bucket                    = var.redpanda_s3_bucket
    s3_path_prefix               = var.redpanda_s3_path_prefix
    s3_region                    = var.aws_region
    s3_batching_count            = var.redpanda_s3_batching_count
    s3_batching_period           = var.redpanda_s3_batching_period
    s3_batching_byte_size        = var.redpanda_s3_batching_byte_size
    snapshot_batch_size          = var.redpanda_snapshot_batch_size
    checkpoint_limit             = var.redpanda_checkpoint_limit
    max_parallel_snapshot_tables = var.max_parallel_snapshot_tables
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

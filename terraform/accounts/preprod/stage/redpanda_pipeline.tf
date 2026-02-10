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
  source = "../../../../modules/iam/user"

  name = "redpanda-s3-pipeline-${var.environment}"

  policy_arns = {
    s3_access = module.redpanda_s3_access_policy.policy_arn
  }

  secret_path = "redpanda/iam-users"
}

# ------------------------------------------------------------------------------
# IAM POLICY FOR S3 ACCESS
# ------------------------------------------------------------------------------

module "redpanda_s3_access_policy" {
  source = "../../../../modules/iam/policy"

  name        = "${var.project_name}-${var.environment}-redpanda-s3-access"
  description = "Allow Redpanda ${var.environment} pipeline to write CDC data to S3"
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
    Name    = "redpanda-s3-access-policy-${var.environment}"
    Purpose = "redpanda-cdc-s3-write"
  })
}

# ------------------------------------------------------------------------------
# REDPANDA SECRETS STORE
# ------------------------------------------------------------------------------
# Store AWS access keys in Redpanda's Secrets Store

resource "redpanda_secret" "aws_access_key_id" {
  name = "AWS_ACCESS_KEY_ID_${upper(var.environment)}"

  secret_data = module.redpanda_s3_pipeline_user.access_key_id

  scope = {
    cluster_id = local.redpanda_cluster_id
  }

  labels = {
    managed_by  = "terraform"
    environment = var.environment
    purpose     = "s3-access"
  }

  depends_on = [
    module.redpanda_s3_pipeline_user
  ]
}

resource "redpanda_secret" "aws_secret_access_key" {
  name = "AWS_SECRET_ACCESS_KEY_${upper(var.environment)}"

  secret_data = module.redpanda_s3_pipeline_user.secret_access_key

  scope = {
    cluster_id = local.redpanda_cluster_id
  }

  labels = {
    managed_by  = "terraform"
    environment = var.environment
    purpose     = "s3-access"
  }

  depends_on = [
    module.redpanda_s3_pipeline_user
  ]
}

# ------------------------------------------------------------------------------
# PIPELINE
# ------------------------------------------------------------------------------

module "redpanda_postgres_to_s3_pipeline" {
  source = "../../../../modules/orchestration/redpanda/pipeline"

  display_name    = var.redpanda_pipeline_name
  description     = "Chimera PostgreSQL CDC to S3 pipeline (${var.environment} environment)"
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
    s3_use_iam_role    = var.redpanda_s3_use_iam_role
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
    redpanda_secret.aws_access_key_id,
    redpanda_secret.aws_secret_access_key
  ]
}

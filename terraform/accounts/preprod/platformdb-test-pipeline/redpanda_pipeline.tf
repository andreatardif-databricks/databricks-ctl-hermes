# ==============================================================================
# REDPANDA PIPELINES - MySQL CDC to S3 (one per table)
# ==============================================================================
# Each table gets a dedicated pipeline with its own checkpoint key.
# Adding a table to var.mysql_tables automatically creates a new pipeline.

locals {
  pipeline_name_prefix         = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}"
  reused_credentials_user_name = "${var.project_name}-${var.environment}-${var.aws_region}-ctl-dev-redpanda-s3-pipeline"
  # Build the set of "database.table" qualified names for IAM policy S3 paths
  checkpoint_keys = toset([for t in var.mysql_tables : "${var.mysql_database}_${t}"])
}

# ------------------------------------------------------------------------------
# IAM USER FOR S3 ACCESS (shared across all pipelines)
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
# IAM POLICY FOR S3 ACCESS (shared - covers all checkpoint keys)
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

module "ctl_dev_runtime_user_policy_attachment" {
  source = "../../../modules/iam/user"

  name               = local.reused_credentials_user_name
  create_user        = false
  existing_user_name = local.reused_credentials_user_name
  create_access_key  = false

  policy_arns = {
    s3_access = module.redpanda_s3_access_policy.arn
  }
}

# ------------------------------------------------------------------------------
# PIPELINES (one per table)
# ------------------------------------------------------------------------------

module "redpanda_mysql_to_s3_pipeline" {
  source   = "../../../modules/orchestration/redpanda/pipeline"
  for_each = toset(var.mysql_tables)

  display_name    = "${local.pipeline_name_prefix}-cdc-${each.key}"
  description     = "MySQL CDC pipeline for ${var.mysql_database}.${each.key} (${var.workspace})"
  cluster_api_url = local.redpanda_cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  config_yaml = templatefile("${path.module}/../../../modules/orchestration/redpanda/templates/mysql_cdc_to_s3.yaml", {
    mysql_dsn_secret_ref      = format("$${secrets.%s}", var.mysql_dsn_secret_name)
    mysql_aws_endpoint        = var.mysql_aws_endpoint
    mysql_iam_role_arn        = module.redpanda_platformdb_test_db_role.role_arn
    mysql_tables              = jsonencode([each.key])
    aws_key_id_secret_ref     = format("$${secrets.%s}", var.aws_access_key_id_secret_name)
    aws_secret_key_secret_ref = format("$${secrets.%s}", var.aws_secret_access_key_secret_name)
    s3_bucket                 = var.redpanda_s3_bucket
    s3_path_prefix            = var.redpanda_s3_path_prefix
    s3_region                 = var.aws_region
    s3_batching_count         = var.redpanda_s3_batching_count
    s3_batching_period        = var.redpanda_s3_batching_period
    snapshot_max_batch_size   = var.redpanda_snapshot_max_batch_size
    checkpoint_limit          = var.redpanda_checkpoint_limit
    checkpoint_key            = "${var.mysql_database}_${each.key}"
  })

  resources = {
    memory_shares = var.redpanda_pipeline_memory
    cpu_shares    = var.redpanda_pipeline_cpu
  }

  tags = merge(var.common_tags, {
    Source      = "mysql-platformdb-test"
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
    module.redpanda_s3_pipeline_user,
    module.ctl_dev_runtime_user_policy_attachment
  ]
}

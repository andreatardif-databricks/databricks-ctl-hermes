# ==============================================================================
# REDPANDA PIPELINE - Platform DB Dev MySQL CDC to S3
# ==============================================================================
# Uses RDS IAM auth to connect to platform-db-us-east-1-dev (us-staging, 092841053073).
# The Redpanda Connect pipeline assumes a cross-account IAM role in us-staging
# to generate RDS auth tokens - no static MySQL passwords needed.
#
# Writes to S3 in preprod account via shared ctl-dev IAM user credentials.

locals {
  pipeline_name_prefix = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}"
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
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "${local.pipeline_name_prefix}-redpanda-s3-access-policy"
    Purpose = "redpanda-cdc-s3-write"
  })
}


# ==============================================================================
# VRD PIPELINES — one dedicated pipeline per table
# ==============================================================================
# Each VRD table gets its own pipeline with an independent binlog checkpoint.
# This allows per-table reload/re-snapshot without affecting other VRD tables.
#
# S3 data:       s3://{bucket}/{prefix}vrd/{database}/{table}/{timestamp}.json
# S3 checkpoint: s3://{bucket}/{prefix}vrd/{table}/checkpoint.json
#
# The checkpoint lives under {prefix}vrd/ — already covered by the
# ReadWriteObjects statement in redpanda_s3_access_policy ({prefix}*).
# No additional IAM policy needed.
# ==============================================================================

module "redpanda_vrd_pipeline" {
  source   = "../../../modules/orchestration/redpanda/pipeline"
  for_each = toset(var.platformdb_vrd_tables)

  display_name    = "${local.pipeline_name_prefix}-cdc-${each.key}"
  description     = "VRD MySQL CDC pipeline for ${var.mysql_database}.${each.key} (${var.workspace}, IAM auth)"
  cluster_api_url = local.redpanda_cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  config_yaml = templatefile("${path.module}/../../../modules/orchestration/redpanda/templates/mysql_cdc_to_s3.yaml", {
    mysql_dsn_secret_ref      = format("$${secrets.%s}", var.mysql_dsn_secret_name)
    mysql_aws_endpoint        = var.mysql_aws_endpoint
    mysql_iam_role_arn        = var.mysql_iam_role_arn
    mysql_tables              = jsonencode([each.key])
    aws_key_id_secret_ref     = format("$${secrets.%s}", var.aws_access_key_id_secret_name)
    aws_secret_key_secret_ref = format("$${secrets.%s}", var.aws_secret_access_key_secret_name)
    mysql_database            = var.mysql_database
    s3_bucket                 = var.redpanda_s3_bucket
    s3_path_prefix            = "${var.redpanda_s3_path_prefix}vrd/"
    s3_region                 = var.aws_region
    s3_batching_count         = var.redpanda_s3_batching_count
    s3_batching_period        = var.redpanda_s3_batching_period
    s3_batching_byte_size     = var.redpanda_s3_batching_byte_size
    snapshot_max_batch_size   = var.redpanda_snapshot_max_batch_size
    checkpoint_limit          = var.redpanda_checkpoint_limit
    checkpoint_key            = "${var.redpanda_s3_path_prefix}vrd/${each.key}/checkpoint/checkpoint.json"
  })

  resources = {
    memory_shares = var.redpanda_pipeline_memory
    cpu_shares    = var.redpanda_pipeline_cpu
  }

  tags = merge(var.common_tags, {
    Source      = "platform-db-dev"
    Destination = "s3"
    Pipeline    = "cdc-vrd"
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

# ==============================================================================
# NON-VRD PIPELINE — single shared pipeline for all non-VRD tables
# ==============================================================================
# All non-VRD tables share one pipeline with a single binlog checkpoint.
# Adding a new table to var.platformdb_non_vrd_tables will trigger a full re-snapshot
# of ALL non-VRD tables (shared checkpoint limitation).
#
# S3 data:       s3://{bucket}/{prefix}non-vrd/{database}/{table}/{timestamp}.json
# S3 checkpoint: s3://{bucket}/{prefix}non-vrd/checkpoint.json
#
# The checkpoint lives under {prefix}non-vrd/ — already covered by the
# ReadWriteObjects statement in redpanda_s3_access_policy ({prefix}*).
# No additional IAM policy needed.
# ==============================================================================

module "redpanda_non_vrd_pipeline" {
  source = "../../../modules/orchestration/redpanda/pipeline"

  display_name    = "${local.pipeline_name_prefix}-cdc"
  description     = "Non-VRD MySQL CDC pipeline for ${var.mysql_database} (${var.workspace}, native auth)"
  cluster_api_url = local.redpanda_cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  config_yaml = templatefile("${path.module}/../../../modules/orchestration/redpanda/templates/mysql_cdc_to_s3_native_auth.yaml", {
    mysql_dsn_secret_ref      = format("$${secrets.%s}", var.mysql_dsn_secret_name)
    mysql_tables              = jsonencode(var.platformdb_non_vrd_tables)
    aws_key_id_secret_ref     = format("$${secrets.%s}", var.aws_access_key_id_secret_name)
    aws_secret_key_secret_ref = format("$${secrets.%s}", var.aws_secret_access_key_secret_name)
    mysql_database            = var.mysql_database
    s3_bucket                 = var.redpanda_s3_bucket
    s3_path_prefix            = "${var.redpanda_s3_path_prefix}non-vrd/"
    s3_region                 = var.aws_region
    s3_batching_count         = var.redpanda_s3_batching_count
    s3_batching_period        = var.redpanda_s3_batching_period
    s3_batching_byte_size     = var.redpanda_s3_batching_byte_size
    snapshot_max_batch_size   = var.redpanda_snapshot_max_batch_size
    checkpoint_limit          = var.redpanda_checkpoint_limit
    checkpoint_key            = "${var.redpanda_s3_path_prefix}non-vrd/checkpoint/checkpoint.json"
  })

  resources = {
    memory_shares = var.redpanda_pipeline_memory
    cpu_shares    = var.redpanda_pipeline_cpu
  }

  tags = merge(var.common_tags, {
    Source      = "platform-db-dev"
    Destination = "s3"
    Pipeline    = "cdc-non-vrd"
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

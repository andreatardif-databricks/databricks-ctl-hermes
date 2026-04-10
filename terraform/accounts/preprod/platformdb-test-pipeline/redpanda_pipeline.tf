# ==============================================================================
# REDPANDA PIPELINES - MySQL CDC to S3 (one per table)
# ==============================================================================
# Each table gets a dedicated pipeline with its own checkpoint key.
# Adding a table to var.mysql_tables automatically creates a new pipeline.
# Updated: fix/mysql-cdc-flat-mapping - no-op metadata refresh to trigger Spacelift.

locals {
  pipeline_name_prefix = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}"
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
    mysql_database            = var.mysql_database
    s3_bucket                 = var.redpanda_s3_bucket
    s3_path_prefix            = var.redpanda_s3_path_prefix
    s3_region                 = var.aws_region
    s3_batching_count         = var.redpanda_s3_batching_count
    s3_batching_period        = var.redpanda_s3_batching_period
    s3_batching_byte_size     = var.redpanda_s3_batching_byte_size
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
    module.redpanda_s3_pipeline_user
  ]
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
  for_each = toset(var.mysql_vrd_tables)

  display_name    = "${local.pipeline_name_prefix}-cdc-vrd-${each.key}"
  description     = "VRD MySQL CDC pipeline for ${var.mysql_database}.${each.key} (${var.workspace})"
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
    mysql_database            = var.mysql_database
    s3_bucket                 = var.redpanda_s3_bucket
    s3_path_prefix            = "${var.redpanda_s3_path_prefix}vrd/"
    s3_region                 = var.aws_region
    s3_batching_count         = var.redpanda_s3_batching_count
    s3_batching_period        = var.redpanda_s3_batching_period
    s3_batching_byte_size     = var.redpanda_s3_batching_byte_size
    snapshot_max_batch_size   = var.redpanda_snapshot_max_batch_size
    checkpoint_limit          = var.redpanda_checkpoint_limit
    checkpoint_key            = "${var.redpanda_s3_path_prefix}vrd/${each.key}/checkpoint.json"
  })

  resources = {
    memory_shares = var.redpanda_pipeline_memory
    cpu_shares    = var.redpanda_pipeline_cpu
  }

  tags = merge(var.common_tags, {
    Source      = "mysql-platformdb-test"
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
# Adding a new table to var.mysql_non_vrd_tables will trigger a full re-snapshot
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

  display_name    = "${local.pipeline_name_prefix}-cdc-non-vrd"
  description     = "Non-VRD MySQL CDC pipeline for ${var.mysql_database} (${var.workspace})"
  cluster_api_url = local.redpanda_cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  config_yaml = templatefile("${path.module}/../../../modules/orchestration/redpanda/templates/mysql_cdc_to_s3.yaml", {
    mysql_dsn_secret_ref      = format("$${secrets.%s}", var.mysql_dsn_secret_name)
    mysql_aws_endpoint        = var.mysql_aws_endpoint
    mysql_iam_role_arn        = module.redpanda_platformdb_test_db_role.role_arn
    mysql_tables              = jsonencode(var.mysql_non_vrd_tables)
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
    checkpoint_key            = "${var.redpanda_s3_path_prefix}non-vrd/checkpoint.json"
  })

  resources = {
    memory_shares = var.redpanda_pipeline_memory
    cpu_shares    = var.redpanda_pipeline_cpu
  }

  tags = merge(var.common_tags, {
    Source      = "mysql-platformdb-test"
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

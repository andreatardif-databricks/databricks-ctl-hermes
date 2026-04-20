# ==============================================================================
# REDPANDA PIPELINE - Platform DB Stage MySQL CDC to S3
# ==============================================================================
# Uses RDS IAM auth to connect to platform-db-us-east-1-stage (us-staging, 092841053073).
# The Redpanda Connect pipeline assumes the cross-account IAM role (created by DBA)
# to generate RDS auth tokens - no static MySQL passwords needed.
#
# Writes to S3 via the shared ctl-stage IAM user (ctl-stage* policy covers ctl-stage/platform-db-stage/).
#
# VRD tables     → 1 dedicated pipeline per table, independent binlog checkpoint
# Non-VRD tables → 1 shared pipeline, shared binlog checkpoint
# Both use IAM auth (mysql_cdc_to_s3.yaml).

locals {
  pipeline_name_prefix = "${var.project_name}-${var.environment}-${var.aws_region}-${var.workspace}"
}

# ==============================================================================
# VRD PIPELINES — one dedicated pipeline per table
# ==============================================================================
# Each VRD table gets its own pipeline with an independent binlog checkpoint.
# Adding a new table here does NOT re-snapshot other VRD tables.
#
# S3 data:       s3://{bucket}/{prefix}vrd/{table}/{timestamp}.json
# S3 checkpoint: s3://{bucket}/{prefix}vrd/{table}/checkpoint/checkpoint.json
# ==============================================================================

module "redpanda_vrd_pipeline" {
  source   = "../../../../modules/orchestration/redpanda/pipeline"
  for_each = toset(var.platformdb_vrd_tables)

  display_name    = "${local.pipeline_name_prefix}-cdc-${each.key}"
  description     = "VRD MySQL CDC pipeline for ${var.mysql_database}.${each.key} (${var.workspace}, IAM auth)"
  cluster_api_url = local.redpanda_cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  config_yaml = templatefile("${path.module}/../../../../modules/orchestration/redpanda/templates/mysql_cdc_to_s3.yaml", {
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
    Source      = "platform-db-stage"
    Destination = "s3"
    Pipeline    = "cdc-vrd"
    Table       = each.key
  })

  timeouts = {
    create = "10m"
    update = "10m"
    delete = "5m"
  }
}

# ==============================================================================
# NON-VRD PIPELINE — single shared pipeline for all non-VRD tables
# ==============================================================================
# All non-VRD tables share one pipeline with a single binlog checkpoint.
# Adding a new table to platformdb_non_vrd_tables will trigger a full re-snapshot
# of ALL non-VRD tables (shared checkpoint limitation).
#
# S3 data:       s3://{bucket}/{prefix}non-vrd/{table}/{timestamp}.json
# S3 checkpoint: s3://{bucket}/{prefix}non-vrd/checkpoint/checkpoint.json
# ==============================================================================

module "redpanda_non_vrd_pipeline" {
  source = "../../../../modules/orchestration/redpanda/pipeline"

  display_name    = "${local.pipeline_name_prefix}-cdc"
  description     = "Non-VRD MySQL CDC pipeline for ${var.mysql_database} (${var.workspace}, IAM auth)"
  cluster_api_url = local.redpanda_cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  config_yaml = templatefile("${path.module}/../../../../modules/orchestration/redpanda/templates/mysql_cdc_to_s3.yaml", {
    mysql_dsn_secret_ref      = format("$${secrets.%s}", var.mysql_dsn_secret_name)
    mysql_aws_endpoint        = var.mysql_aws_endpoint
    mysql_iam_role_arn        = var.mysql_iam_role_arn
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
    Source      = "platform-db-stage"
    Destination = "s3"
    Pipeline    = "cdc-non-vrd"
  })

  timeouts = {
    create = "10m"
    update = "10m"
    delete = "5m"
  }
}

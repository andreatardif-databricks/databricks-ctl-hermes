# ==============================================================================
# PLATFORM DB DEV CDC PIPELINE
# ==============================================================================
# CDC pipeline for the message table from platform-db-us-east-1-dev
# (us-staging account, 092841053073) using RDS IAM auth.
#
# Cross-account IAM role in us-staging generates RDS auth tokens -
# no static MySQL password needed.

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"
workspace    = "platform-db-dev"

common_tags = {
  Project     = "hermes"
  Environment = "preprod"
  Region      = "us-east-1"
  ManagedBy   = "terraform"
  Component   = "redpanda-cdc-pipeline"
  Purpose     = "platform-db-dev-cdc-to-s3"
}

# ------------------------------------------------------------------------------
# MySQL Source Configuration (IAM auth)
# ------------------------------------------------------------------------------
mysql_aws_endpoint    = "platform-db-us-east-1-dev.cluster-cjy5x3gta8yc.us-east-1.rds.amazonaws.com:3306"
mysql_iam_role_arn    = "arn:aws:iam::092841053073:role/hermes-us-staging-us-east-1-platform-db-dev-redpanda-cdc-iam"
mysql_database        = "ctl"
mysql_dsn_secret_name = "MYSQL_DSN_PLATFORM_DEV"

# Reuse existing ctl-dev S3 credentials already in Redpanda secret store
aws_access_key_id_secret_name     = "AWS_ACCESS_KEY_ID_CTL_DEV"
aws_secret_access_key_secret_name = "AWS_SECRET_ACCESS_KEY_CTL_DEV"

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
redpanda_s3_bucket      = "hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw"
redpanda_s3_path_prefix = "ctl-dev-cdc/platform-db-dev/"

redpanda_s3_batching_count       = 50000
redpanda_s3_batching_period      = "60s"
redpanda_s3_batching_byte_size   = 134217728 # 128 MB
redpanda_checkpoint_limit        = 75000
redpanda_snapshot_max_batch_size = 50000

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_state  = "stopped" # start stopped; manually start after verifying secrets
redpanda_pipeline_memory = "2G"
redpanda_pipeline_cpu    = "1"
redpanda_allow_deletion  = true

# ==============================================================================
# VRD / NON-VRD TABLE CLASSIFICATION
# ==============================================================================
#
# VRD tables     → 1 dedicated pipeline per table, independent binlog checkpoint
# Non-VRD tables → 1 shared pipeline, shared binlog checkpoint
#
# Any table requiring Private AI scrubbing must live in the VRD list.
# Adding a new table to mysql_non_vrd_tables will trigger a full re-snapshot
# of all non-VRD tables (single shared checkpoint limitation).
# ==============================================================================

mysql_vrd_tables = [
  "message",
]

mysql_non_vrd_tables = []

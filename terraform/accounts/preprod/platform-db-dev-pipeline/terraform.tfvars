# ==============================================================================
# PLATFORM DB DEV CDC PIPELINE
# ==============================================================================
# Temporary native-auth pipeline to CDC the message table from the dev
# platform DB. Will migrate to IAM auth once DATA-2026 enables it.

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
# MySQL Source Configuration
# ------------------------------------------------------------------------------
mysql_database        = "ctl"
mysql_dsn_secret_name = "MYSQL_DSN_PLATFORM_DEV"

# Starting with message table only
mysql_tables = [
  "message",
]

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

# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"
workspace    = "platformdb-test"

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project     = "hermes"
  Environment = "preprod"
  Region      = "us-east-1"
  ManagedBy   = "terraform"
  Component   = "redpanda-cdc-pipeline"
  Purpose     = "platformdb-cdc-to-s3"
}

# ------------------------------------------------------------------------------
# MySQL Source Configuration
# ------------------------------------------------------------------------------
mysql_aws_endpoint = "hermes-platformdb-test.cluster-cbysgk6e0u2x.us-east-1.rds.amazonaws.com:3306"
mysql_tables = [
  "ctl_from_prod.conversation",
  "ctl_from_prod.conversation_tag",
  "ctl_from_prod.conversation_state_log"
]
mysql_server_id = "12345"

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
redpanda_s3_bucket          = "hermes-preprod-us-east-1-platformdb-test-redpanda-ingest-raw"
redpanda_s3_path_prefix     = "platformdb-test-cdc/"
redpanda_s3_batching_count  = 1000
redpanda_s3_batching_period = "60s"

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_name   = "hermes-preprod-us-east-1-platformdb-test-mysql-cdc-pipeline"
redpanda_pipeline_state  = "stopped" # Start as stopped for safety
redpanda_pipeline_memory = "4G"
redpanda_pipeline_cpu    = "1"
redpanda_allow_deletion  = true # Test environment - safe to delete

# ------------------------------------------------------------------------------
# CDC Pipeline Tuning
# ------------------------------------------------------------------------------
max_parallel_snapshot_tables = 1

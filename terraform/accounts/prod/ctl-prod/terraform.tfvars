# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "prod"
aws_region   = "us-east-1"
workspace    = "ctl-prod"

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project             = "hermes"
  Environment         = "prod"
  Region              = "us-east-1"
  DatabricksWorkspace = "ctl-prod"
  ManagedBy           = "terraform"
  Component           = "redpanda-cdc-pipeline"
  Purpose             = "chimera-cdc-to-s3"
}

# ------------------------------------------------------------------------------
# PostgreSQL Source Configuration
# ------------------------------------------------------------------------------
postgres_aws_endpoint = "shared-chimera-prod-backend.cluster-cla2iic6qw5k.us-east-1.rds.amazonaws.com:5432"
postgres_iam_role_arn = "arn:aws:iam::471112657116:role/hermes-prod-us-east-1-chimera-prod-db-redpanda-cdc-iam"
postgres_tables = [
  "follow_up_prompts_ctl",
  "follow_ups_ctl",
  "follow_up_attempts_ctl"
]
postgres_slot_name = "repanda_replication_slot"

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
redpanda_s3_bucket          = "hermes-prod-us-east-1-ctl-prod-redpanda-ingest-raw"
redpanda_s3_path_prefix     = "ctl-prod-cdc/"
redpanda_s3_batching_count  = 1000
redpanda_s3_batching_period = "60s"

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_name   = "hermes-prod-us-east-1-ctl-prod-chimera-cdc-pipeline"
redpanda_pipeline_state  = "stopped"
redpanda_pipeline_memory = "4G"
redpanda_pipeline_cpu    = "1"
redpanda_allow_deletion  = true

# ------------------------------------------------------------------------------
# CDC Pipeline Tuning
# ------------------------------------------------------------------------------
max_parallel_snapshot_tables = 1

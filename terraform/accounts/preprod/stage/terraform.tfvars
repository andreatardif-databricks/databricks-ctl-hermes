# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"
workspace    = "ctl-stage"

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project     = "hermes"
  Environment = "preprod"
  Region      = "us-east-1"
  workspace   = "ctl-stage"
  ManagedBy   = "terraform"
  Component   = "redpanda-cdc-pipeline"
  Purpose     = "chimera-cdc-to-s3"
}

# ------------------------------------------------------------------------------
# PostgreSQL Source Configuration
# ------------------------------------------------------------------------------
postgres_dsn              = "postgres://redpanda_cdc_iam@shared-chimera-stage-backend.cluster-cbysgk6e0u2x.us-east-1.rds.amazonaws.com:5432/chimera_backend?sslmode=require"
postgres_tables           = ["public.messages", "public.conversations"]
postgres_slot_name        = "redpanda_stage_slot"
postgres_publication_name = "redpanda_stage_pub"
postgres_snapshot_mode    = "initial"
postgres_use_iam_auth     = true

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
# Stage environment writes to hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw bucket
redpanda_s3_bucket          = "hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw"
redpanda_s3_path_prefix     = "ctl-stage-cdc/"
redpanda_s3_use_iam_role    = false # Redpanda Connect requires access keys
redpanda_s3_batching_count  = 1000
redpanda_s3_batching_period = "60s"
redpanda_s3_batching_size   = 10485760 # 10MB

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_name   = "hermes-preprod-us-east-1-ctl-stage-chimera-cdc-pipeline"
redpanda_pipeline_state  = "stopped" # Start as stopped for safety
redpanda_pipeline_memory = "2Gi"
redpanda_pipeline_cpu    = "1000m"
redpanda_allow_deletion  = false # Stage environment - be careful

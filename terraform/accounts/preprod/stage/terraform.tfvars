# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "stage"
aws_region   = "us-east-1"

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project     = "hermes"
  Environment = "stage"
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
# Stage environment writes to redpanda-ingest-raw-stage bucket
redpanda_s3_bucket          = "redpanda-ingest-raw-stage"
redpanda_s3_path_prefix     = "stage-cdc/"
redpanda_s3_use_iam_role    = false # Redpanda Connect requires access keys
redpanda_s3_batching_count  = 1000
redpanda_s3_batching_period = "60s"
redpanda_s3_batching_size   = 10485760 # 10MB

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_name   = "chimera-cdc-stage-pipeline"
redpanda_pipeline_state  = "stopped" # Start as stopped for safety
redpanda_pipeline_memory = "2Gi"
redpanda_pipeline_cpu    = "1000m"
redpanda_allow_deletion  = false # Stage environment - be careful

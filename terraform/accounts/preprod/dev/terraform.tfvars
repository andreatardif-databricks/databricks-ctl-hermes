# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "dev"
aws_region   = "us-east-1"

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project     = "hermes"
  Environment = "dev"
  ManagedBy   = "terraform"
  Component   = "redpanda-cdc-pipeline"
  Purpose     = "chimera-cdc-to-s3"
}

# ------------------------------------------------------------------------------
# PostgreSQL Source Configuration
# ------------------------------------------------------------------------------
postgres_dsn              = "postgres://redpanda_cdc_iam@shared-chimera-dev-backend.cluster-cbysgk6e0u2x.us-east-1.rds.amazonaws.com:5432/chimera_backend?sslmode=require"
postgres_tables           = ["public.messages", "public.conversations"]
postgres_slot_name        = "redpanda_dev_slot"
postgres_publication_name = "redpanda_dev_pub"
postgres_snapshot_mode    = "initial"
postgres_use_iam_auth     = true

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
# Dev environment writes to redpanda-ingest-raw-dev bucket
redpanda_s3_bucket          = "redpanda-ingest-raw-dev"
redpanda_s3_path_prefix     = "dev-cdc/"
redpanda_s3_use_iam_role    = false # Redpanda Connect requires access keys
redpanda_s3_batching_count  = 1000
redpanda_s3_batching_period = "60s"
redpanda_s3_batching_size   = 10485760 # 10MB

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_name   = "chimera-cdc-dev-pipeline"
redpanda_pipeline_state  = "stopped" # Start as stopped for safety
redpanda_pipeline_memory = "2Gi"
redpanda_pipeline_cpu    = "1000m"
redpanda_allow_deletion  = true # Dev environment - safe to delete

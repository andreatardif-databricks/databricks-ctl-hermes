# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"
workspace    = "ctl-dev"


# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project             = "hermes"
  Environment         = "preprod"
  Region              = "us-east-1"
  DatabricksWorkspace = "ctl-dev"
  ManagedBy           = "terraform"
  Component           = "redpanda-cdc-pipeline"
  Purpose             = "chimera-cdc-to-s3"
}

# ------------------------------------------------------------------------------
# PostgreSQL Source Configuration
# ------------------------------------------------------------------------------
postgres_aws_endpoint = "shared-chimera-dev-backend.cluster-cbysgk6e0u2x.us-east-1.rds.amazonaws.com:5432"
postgres_iam_role_arn = "arn:aws:iam::533267194638:role/hermes-preprod-us-east-1-chimera-dev-db-redpanda-cdc-iam"
postgres_tables = [
  "follow_up_prompts_dedryrun",
  "follow_ups_dedryrun",
  "follow_up_attempts_dedryrun"
]
postgres_slot_name = "redpanda_dev_slot"

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
# Dev environment writes to hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw bucket
redpanda_s3_bucket          = "hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw"
redpanda_s3_path_prefix     = "ctl-dev-cdc/"
redpanda_s3_batching_count  = 1000
redpanda_s3_batching_period = "60s"

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_name   = "hermes-preprod-us-east-1-ctl-dev-chimera-cdc-pipeline"
redpanda_pipeline_state  = "stopped" # Start as stopped for safety
redpanda_pipeline_memory = "4G"
redpanda_pipeline_cpu    = "1"
redpanda_allow_deletion  = true # Dev environment - safe to delete

# ------------------------------------------------------------------------------
# CDC Pipeline Tuning
# ------------------------------------------------------------------------------
max_parallel_snapshot_tables = 1

# Superset parquet schema covering all CDC tables (attempts, prompts, follow_ups).
# Columns not present in a given table are written as null.
parquet_schema = [
  { name = "_table",                 type = "UTF8" },
  { name = "operation",              type = "UTF8" },
  { name = "id",                     type = "UTF8" },
  { name = "affiliate_id",           type = "UTF8" },
  { name = "conversation_id",        type = "UTF8" },
  { name = "followup_id",            type = "UTF8" },
  { name = "followup_prompt_id",     type = "UTF8" },
  { name = "texter_id",              type = "UTF8" },
  { name = "source_conversation_id", type = "UTF8" },
  { name = "status",                 type = "UTF8" },
  { name = "notes",                  type = "UTF8" },
  { name = "context",                type = "UTF8" },
  { name = "name",                   type = "UTF8" },
  { name = "offered",                type = "UTF8" },
  { name = "consented",              type = "UTF8" },
  { name = "availability",           type = "UTF8" },
  { name = "language",               type = "UTF8" },
  { name = "scheduled_for",          type = "UTF8" },
  { name = "created_at",             type = "UTF8" },
  { name = "updated_at",             type = "UTF8" },
]

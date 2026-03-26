# ==============================================================================
# PROJECT CONFIGURATION
# Per-table PostgreSQL CDC pipelines for Chimera (one pipeline per table)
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
postgres_aws_endpoint     = "shared-chimera-prod-backend.cluster-cla2iic6qw5k.us-east-1.rds.amazonaws.com:5432"
postgres_iam_role_arn     = "arn:aws:iam::471112657116:role/hermes-prod-us-east-1-chimera-prod-db-redpanda-cdc-iam"
postgres_slot_name_prefix = "chimera_cdc_prod"
postgres_tables = [
  "follow_up_prompts_ctl",
  "follow_ups_ctl",
  "follow_up_attempts_ctl"
]

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
redpanda_s3_bucket      = "hermes-prod-us-east-1-ctl-prod-redpanda-ingest-raw"
redpanda_s3_path_prefix = "ctl-prod-cdc/"

# BATCHING EXPLAINED
# ------------------
# s3_batching_count  -- how many rows to accumulate before writing a JSON file.
#                       A batch is flushed when EITHER count OR period is reached,
#                       whichever comes first.
#
# s3_batching_period -- wall-clock timer that flushes the batch every N seconds
#                       regardless of how many rows have accumulated.
#
# WHY A HIGH count DOES NOT REDUCE CDC FILE FREQUENCY
# During CDC (ongoing changes), the row rate is low -- maybe a few rows per minute.
# The 60s period timer fires first and flushes those few rows as a (small) file.
# count=50000 is never reached during CDC, so the file is always driven by period.
# High count only matters during the initial snapshot, where rows flood in fast
# enough that the batch fills to 50k before the 60s timer fires -- producing far
# fewer, denser files (e.g. a 500k-row table: 10 files instead of 500).
#
# WHY checkpoint_limit MUST EXCEED s3_batching_count
# checkpoint_limit is the maximum number of rows postgres_cdc will keep "in-flight"
# (read from Postgres, not yet acknowledged back as written to S3). During batch
# accumulation, all rows in the batch are in-flight. If checkpoint_limit <
# batching_count, postgres_cdc hits its cap before the batch is full and stops
# reading -- the batch stalls, nothing flows in, and eventually the 60s period
# timer flushes a tiny partial batch. checkpoint_limit must be comfortably
# above batching_count to let the full batch fill without choking the input.
redpanda_s3_batching_count     = 50000     # rows per JSON file during snapshot
redpanda_s3_batching_period    = "60s"     # CDC files flush every 60s regardless of count
redpanda_s3_batching_byte_size = 134217728 # 128 MB -- early flush if batch grows large before count is reached
redpanda_checkpoint_limit      = 75000     # must be > batching_count
redpanda_snapshot_batch_size   = 50000     # aligned with batching_count -- 1 SELECT per file

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_state  = "stopped" # Start as stopped for safety
redpanda_pipeline_memory = "4G"
redpanda_pipeline_cpu    = "1"
redpanda_allow_deletion  = true

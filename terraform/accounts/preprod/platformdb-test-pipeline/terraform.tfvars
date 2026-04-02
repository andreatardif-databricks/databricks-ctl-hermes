# ==============================================================================
# PROJECT CONFIGURATION
# DATA-1900: Per-table MySQL CDC pipelines (one pipeline per table)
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
mysql_aws_endpoint    = "hermes-platformdb-test.cluster-cbysgk6e0u2x.us-east-1.rds.amazonaws.com:3306"
mysql_database        = "ctl_from_prod"
mysql_dsn_secret_name = "MYSQL_DSN_PLATFORMDB_TEST"

# Reuse existing preprod S3 credentials already present in Redpanda secret store
aws_access_key_id_secret_name     = "AWS_ACCESS_KEY_ID_CTL_DEV"
aws_secret_access_key_secret_name = "AWS_SECRET_ACCESS_KEY_CTL_DEV"

mysql_tables = [
  "conversation",
  "escalation",
  "good_egg",
  "message",
  "note",
  "texter_survey_response_value",
  "survey_value",
  "search_term",
  "reporting_log_value",
  "user",
  "user_profile_value",
  "level_change",
  "survey",
  "actor",
  "conversation_participation",
  "good_egg_type",
  "survey_question",
  "conversation_state_log",
  "reporting_log",
  "texter_survey_response",
  "action_item",
  "queue_level",
  "transfer",
  "escalation_type",
  "conversation_metadata",
  "actor_conversations",
  "supervisor_assignment_log",
]

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
# Reuse ctl-dev ingest bucket; platformdb-test data lands under its own sub-prefix.
# The ctl-dev IAM user (AWS_ACCESS_KEY_ID_CTL_DEV) already holds write access to
# ctl-dev-cdc/* and has a checkpoint-cache statement for ctl_from_prod_* keys.
redpanda_s3_bucket      = "hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw"
redpanda_s3_path_prefix = "ctl-dev-cdc/platformdb-test/"

# BATCHING EXPLAINED
# ------------------
# s3_batching_count  — how many rows to accumulate before writing a parquet file.
#                      A batch is flushed when EITHER count OR period is reached,
#                      whichever comes first.
#
# s3_batching_period — wall-clock timer that flushes the batch every N seconds
#                      regardless of how many rows have accumulated.
#
# WHY A HIGH count DOES NOT REDUCE CDC FILE FREQUENCY
# During CDC (ongoing changes), the row rate is low — maybe a few rows per minute.
# The 60s period timer fires first and flushes those few rows as a (small) file.
# count=50000 is never reached during CDC, so the file is always driven by period.
# High count only matters during the initial snapshot, where rows flood in fast
# enough that the batch fills to 50k before the 60s timer fires — producing far
# fewer, denser files (e.g. a 500k-row table: 10 files instead of 500).
#
# WHY checkpoint_limit MUST EXCEED s3_batching_count
# checkpoint_limit is the maximum number of rows mysql_cdc will keep "in-flight"
# (read from MySQL, not yet acknowledged back as written to S3). During batch
# accumulation, all rows in the batch are in-flight. If checkpoint_limit <
# batching_count, mysql_cdc hits its cap before the batch is full and stops
# reading — the batch stalls, nothing flows in, and eventually the 60s period
# timer flushes a tiny partial batch. The pipeline deadlocks into the same small-
# file problem we were trying to avoid. checkpoint_limit must be comfortably
# above batching_count to let the full batch fill without choking the input.
redpanda_s3_batching_count     = 50000     # rows per parquet file during snapshot (was 1000)
redpanda_s3_batching_period    = "60s"     # CDC files flush every 60s regardless of count
redpanda_s3_batching_byte_size = 134217728 # 128 MB — early flush if batch grows large before count is reached
# protects against OOM on wide-row tables (e.g. message with encrypted blobs)
# 50k rows × ~2 KB/row ≈ 100 MB; 128 MB gives headroom without fragmenting snapshot files
redpanda_checkpoint_limit        = 75000 # must be > batching_count; default 4096 would deadlock
redpanda_snapshot_max_batch_size = 50000 # aligned with batching_count — each parquet file needs exactly 1 MySQL SELECT
# at the default 5000 this required 10 round-trips per file (was 5000)

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_state  = "stopped" # Start as stopped for safety
redpanda_pipeline_memory = "2G"
redpanda_pipeline_cpu    = "1"
redpanda_allow_deletion  = true # Test environment - safe to delete

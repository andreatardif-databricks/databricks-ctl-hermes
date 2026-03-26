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

# ------------------------------------------------------------------------------
# Synthetic Pipeline Configuration
# ------------------------------------------------------------------------------
synthetic_dsn_secret_name   = "MYSQL_DSN_PLATFORMDB_TEST_SYNTHETIC"
synthetic_insert_interval   = "30s"
synthetic_insert_batch_size = 10
synthetic_insert_count      = 0 # infinite

# Column types:
#   uuid      → uuid_v4()
#   timestamp → now()
#   int       → random_int(min: values[0], max: values[1])  (defaults: 1 / 10000)
#   raw       → values[0] is inserted as a literal Bloblang expression
#   enum      → values[N] picked at random
#
# NOTE: id columns are omitted (AUTO_INCREMENT).
# FK int columns use small ranges (1-50/100) trusting the ctl_from_prod snapshot
# already contains rows with those ids.
# user table inserts may fail if unique-constraint ids don't exist — tune ranges.
synthetic_tables = {

  # ---------------------------------------------------------------------------
  # conversation
  # ---------------------------------------------------------------------------
  conversation = {
    columns = [
      { name = "startTime",                  type = "timestamp" },
      { name = "state",                       type = "enum", values = ["active", "closed", "secured"] },
      { name = "engaged",                     type = "enum", values = ["0", "1"] },
      { name = "handled",                     type = "enum", values = ["0", "1"] },
      { name = "is_ceded",                    type = "enum", values = ["0", "1"] },
      { name = "is_risk_assessed",            type = "enum", values = ["0"] },
      { name = "owner_id",                    type = "int",  values = ["1", "50"] },
      { name = "priority",                    type = "enum", values = ["0"] },
      { name = "conversation_rating",         type = "enum", values = ["0", "1", "2"] },
      { name = "current_sequence_id",         type = "enum", values = ["0"] },
      { name = "num_wait_time_notifications", type = "enum", values = ["0"] },
      { name = "language",                    type = "enum", values = ["en", "es"] },
      { name = "keyword",                     type = "enum", values = ["test", "help", "support"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # escalation
  # ---------------------------------------------------------------------------
  escalation = {
    columns = [
      { name = "counselor_id",      type = "int",       values = ["1", "50"] },
      { name = "submitter_id",      type = "int",       values = ["1", "50"] },
      { name = "type_id",           type = "int",       values = ["1", "5"] },
      { name = "created",           type = "timestamp" },
      { name = "updated",           type = "timestamp" },
      { name = "eject_user",        type = "enum",      values = ["0", "1"] },
      { name = "feedback_provided", type = "enum",      values = ["0", "1"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # good_egg
  # ---------------------------------------------------------------------------
  good_egg = {
    columns = [
      { name = "counselor_id", type = "int",       values = ["1", "50"] },
      { name = "submitter_id", type = "int",       values = ["1", "50"] },
      { name = "type_id",      type = "int",       values = ["1", "5"] },
      { name = "created",      type = "timestamp" },
      { name = "updated",      type = "timestamp" },
    ]
  }

  # ---------------------------------------------------------------------------
  # message
  # ---------------------------------------------------------------------------
  message = {
    columns = [
      { name = "conversation_id", type = "int",       values = ["1", "100"] },
      { name = "actor_id",        type = "int",       values = ["1", "50"] },
      { name = "sequence_id",     type = "int",       values = ["1", "10000"] },
      { name = "type",            type = "enum",      values = ["1", "2"] },
      { name = "status",          type = "enum",      values = ["1"] },
      { name = "timestamp",       type = "timestamp" },
    ]
  }

  # ---------------------------------------------------------------------------
  # note
  # ---------------------------------------------------------------------------
  note = {
    columns = [
      { name = "conversation_id", type = "int",       values = ["1", "100"] },
      { name = "actor_id",        type = "int",       values = ["1", "50"] },
      { name = "timestamp",       type = "timestamp" },
    ]
  }

  # ---------------------------------------------------------------------------
  # reporting_log_value
  # ---------------------------------------------------------------------------
  reporting_log_value = {
    columns = [
      { name = "log_id",      type = "int", values = ["1", "100"] },
      { name = "question_id", type = "int", values = ["1", "50"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # search_term  (conversation_id may be PK — wide range avoids duplicate key)
  # ---------------------------------------------------------------------------
  search_term = {
    columns = [
      { name = "conversation_id", type = "int",  values = ["1", "1000000"] },
      { name = "index_text",      type = "enum", values = ["test", "hello world", "support needed", "need help"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # survey_value  (composite PK survey_id+question_id — wide ranges)
  # ---------------------------------------------------------------------------
  survey_value = {
    columns = [
      { name = "survey_id",   type = "int",  values = ["1", "1000"] },
      { name = "question_id", type = "int",  values = ["1", "100"] },
      { name = "value",       type = "enum", values = ["1", "2", "3", "4", "5"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # texter_survey_response_value
  # ---------------------------------------------------------------------------
  texter_survey_response_value = {
    columns = [
      { name = "response_id",  type = "int",  values = ["1", "10000"] },
      { name = "question_id",  type = "int",  values = ["1", "100"] },
      { name = "value",        type = "enum", values = ["More confident", "More hopeful", "Less alone", "Less depressed", "6"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # user  (many non-null cols; email/username use raw uuid_v4() for uniqueness)
  # Adjust int ranges if FK ids don't exist in the snapshot.
  # ---------------------------------------------------------------------------
  user = {
    columns = [
      { name = "actor_id",                     type = "int",  values = ["1", "1000"] },
      { name = "org_id",                       type = "int",  values = ["1", "5"] },
      { name = "coach_id",                     type = "int",  values = ["1", "50"] },
      { name = "user_profile_id",              type = "int",  values = ["1", "1000"] },
      { name = "lastReleaseNotesRead_id",       type = "int",  values = ["1", "100"] },
      { name = "okta_id",                      type = "int",  values = ["1", "10000"] },
      { name = "counselorLevel",               type = "int",  values = ["1", "4"] },
      { name = "counselorYears",               type = "enum", values = ["0", "1", "2"] },
      { name = "capacity",                     type = "enum", values = ["1"] },
      { name = "enabled",                      type = "enum", values = ["1"] },
      { name = "locked",                       type = "enum", values = ["0"] },
      { name = "expired",                      type = "enum", values = ["0"] },
      { name = "credentials_expired",          type = "enum", values = ["0"] },
      { name = "newbie",                       type = "enum", values = ["0", "1"] },
      { name = "online",                       type = "enum", values = ["0"] },
      { name = "avatar_uploaded",              type = "enum", values = ["0"] },
      { name = "can_receive_email",            type = "enum", values = ["1"] },
      { name = "trainer",                      type = "enum", values = ["0"] },
      { name = "supervisorMode",               type = "enum", values = ["0"] },
      { name = "isCounselorDisplayedAsStaff",  type = "enum", values = ["0"] },
      { name = "is_in_peer_support",           type = "enum", values = ["0"] },
      { name = "is_practicum_student",         type = "enum", values = ["0"] },
      { name = "initial_supervisees_assigned", type = "enum", values = ["0"] },
      { name = "firstName",                    type = "enum", values = ["SynthFirst1", "SynthFirst2", "SynthFirst3", "SynthFirst4"] },
      { name = "lastName",                     type = "enum", values = ["SynthLast1", "SynthLast2", "SynthLast3"] },
      { name = "land_line",                    type = "enum", values = [""] },
      { name = "mobile_phone",                 type = "enum", values = ["0000000000", "1111111111", "2222222222"] },
      { name = "two_factor_auth_type",         type = "enum", values = ["text-message"] },
      { name = "two_factor_code",              type = "enum", values = ["0000000"] },
      { name = "password",                     type = "enum", values = ["dGVzdF9wYXNzd29yZF9oYXNo"] },
      { name = "salt",                         type = "enum", values = ["synth00000000000000000000000000a"] },
      { name = "created_on",                   type = "timestamp" },
      { name = "last_login",                   type = "timestamp" },
      { name = "password_changed_on",          type = "timestamp" },
      { name = "password_requested_at",        type = "timestamp" },
      { name = "two_factor_code_expires",      type = "timestamp" },
      { name = "email",              type = "raw", values = ["\"synth-\" + uuid_v4() + \"@synthetic.test\""] },
      { name = "email_canonical",    type = "raw", values = ["\"synth-\" + uuid_v4() + \"@synthetic.test\""] },
      { name = "username",           type = "raw", values = ["\"synth-\" + uuid_v4() + \"@synthetic.test\""] },
      { name = "username_canonical", type = "raw", values = ["\"synth-\" + uuid_v4() + \"@synthetic.test\""] },
      { name = "confirmation_token", type = "raw", values = ["uuid_v4()"] },
      { name = "roles",              type = "raw", values = ["`a:0:{}`"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # user_profile_value
  # ---------------------------------------------------------------------------
  user_profile_value = {
    columns = [
      { name = "user_profile_id",       type = "int",       values = ["1", "1000"] },
      { name = "user_profile_field_id", type = "int",       values = ["1", "50"] },
      { name = "time_last_edited",      type = "timestamp" },
      { name = "value",                 type = "enum",      values = ["", "1", "0", "test value"] },
    ]
  }
}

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
  # conversation (all 34 columns; null columns use raw null)
  # ---------------------------------------------------------------------------
  conversation = {
    columns = [
      { name = "active_auto_message_bot_conversation_id", type = "int",       values = ["1", "100000"] },
      { name = "addedToQueue",                            type = "timestamp" },
      { name = "conversation_feedback_description",       type = "enum",      values = ["The counselor was very helpful.", "Could have been more supportive.", "Great experience overall."] },
      { name = "conversation_rating",                     type = "int",       values = ["0", "5"] },
      { name = "endTime",                                 type = "timestamp" },
      { name = "engaged",                                 type = "int",       values = ["0", "1"] },
      { name = "externalId",                              type = "int",       values = ["1", "1000000"] },
      { name = "firstMessage_id",                         type = "int",       values = ["1", "100000000"] },
      { name = "handled",                                 type = "int",       values = ["0", "1"] },
      { name = "hash",                                    type = "enum",      values = ["abc123def456", "789xyz012abc", "deadbeef1234"] },
      { name = "is_ceded",                                type = "int",       values = ["0", "1"] },
      { name = "is_risk_assessed",                        type = "int",       values = ["0", "1"] },
      { name = "is_stopped",                              type = "int",       values = ["0", "1"] },
      { name = "keyword",                                 type = "enum",      values = ["test", "help", "support"] },
      { name = "language",                                type = "enum",      values = ["en", "es"] },
      { name = "load_ts",                                 type = "timestamp" },
      { name = "num_wait_time_notifications",             type = "int",       values = ["0", "10"] },
      { name = "org_id",                                  type = "int",       values = ["1", "1000"] },
      { name = "owner_id",                                type = "int",       values = ["1", "100000"] },
      { name = "post_conversation_survey_end_time",       type = "timestamp" },
      { name = "post_conversation_survey_start_time",     type = "timestamp" },
      { name = "presenting_concern_message_id",           type = "int",       values = ["1", "100000000"] },
      { name = "priority",                                type = "int",       values = ["0", "3"] },
      { name = "priority_predicted",                      type = "int",       values = ["0", "3"] },
      { name = "queue_level_taken_id",                    type = "int",       values = ["1", "1000"] },
      { name = "source",                                  type = "enum",      values = ["sms", "web", "app"] },
      { name = "spike_alert_sent",                        type = "int",       values = ["0", "1"] },
      { name = "startTime",                               type = "timestamp" },
      { name = "state",                                   type = "enum",      values = ["active", "closed", "secured"] },
      { name = "supervisor_notes",                        type = "enum",      values = ["Good session.", "Needs follow-up.", "High risk - escalated."] },
      { name = "takenFromQueue",                          type = "timestamp" },
      { name = "task_timestamp",                          type = "enum",      values = ["2024-01-01 00:00:00", "2024-06-15 12:00:00", "2024-12-31 23:59:59"] },
      { name = "transferObserver_id",                     type = "int",       values = ["1", "100000"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # escalation
  # Nullable/always-null skipped: conversation_id, feedback_reception,
  #   feedback_reception_detail, other_behavior, other_skill
  # ---------------------------------------------------------------------------
  escalation = {
    columns = [
      { name = "additional_information",    type = "enum",      values = ["Needs follow-up.", "High priority case.", "Reviewed and resolved."] },
      { name = "conversation_id",           type = "int",       values = ["1", "100000"] },
      { name = "counselor_id",              type = "int",       values = ["1", "50"] },
      { name = "created",                   type = "timestamp" },
      { name = "eject_user",                type = "int",       values = ["0", "1"] },
      { name = "feedback_provided",         type = "int",       values = ["0", "1"] },
      { name = "feedback_reception",        type = "int",       values = ["1", "100"] },
      { name = "feedback_reception_detail", type = "enum",      values = ["Positive feedback.", "Neutral feedback.", "Negative feedback."] },
      { name = "is_deleted",                type = "int",       values = ["0", "1"] },
      { name = "load_ts",                   type = "timestamp" },
      { name = "other_behavior",            type = "enum",      values = ["Aggressive.", "Unresponsive.", "Cooperative."] },
      { name = "other_skill",               type = "enum",      values = ["Active listening.", "De-escalation.", "Empathy."] },
      { name = "submitter_id",              type = "int",       values = ["1", "50"] },
      { name = "task_timestamp",            type = "enum",      values = ["2024-01-01 00:00:00", "2024-06-15 12:00:00", "2024-12-31 23:59:59"] },
      { name = "type_id",                   type = "int",       values = ["1", "5"] },
      { name = "updated",                   type = "timestamp" },
    ]
  }

  # ---------------------------------------------------------------------------
  # good_egg
  # Nullable/always-null skipped: example_good_egg_id
  # ---------------------------------------------------------------------------
  good_egg = {
    columns = [
      { name = "counselor_id",        type = "int",       values = ["1", "50"] },
      { name = "created",             type = "timestamp" },
      { name = "example_good_egg_id", type = "int",       values = ["1", "1000"] },
      { name = "load_ts",             type = "timestamp" },
      { name = "message",             type = "enum",      values = ["Great work on this session.", "Excellent de-escalation skills.", "Outstanding empathy shown."] },
      { name = "submitter_id",        type = "int",       values = ["1", "50"] },
      { name = "task_timestamp",      type = "enum",      values = ["2024-01-01 00:00:00", "2024-06-15 12:00:00", "2024-12-31 23:59:59"] },
      { name = "type_id",             type = "int",       values = ["1", "5"] },
      { name = "updated",             type = "timestamp" },
    ]
  }

  # ---------------------------------------------------------------------------
  # message
  # ---------------------------------------------------------------------------
  message = {
    columns = [
      { name = "actor_id",          type = "int",       values = ["1", "50"] },
      { name = "conversation_id",   type = "int",       values = ["1", "100000"] },
      { name = "delivery_error",    type = "enum",      values = ["timeout", "delivery_failed", "unknown_error"] },
      { name = "load_ts",           type = "timestamp" },
      { name = "media_mimetype",    type = "enum",      values = ["image/jpeg", "image/png", "application/pdf"] },
      { name = "media_uri",         type = "enum",      values = ["https://media.example.com/a.jpg", "https://media.example.com/b.png"] },
      { name = "message",           type = "enum",      values = ["Synthetic test message.", "Hello, how can I help?", "Please reach out if you need support."] },
      { name = "remote_message_id", type = "enum",      values = ["rmsg-001", "rmsg-002", "rmsg-003"] },
      { name = "retries",           type = "int",       values = ["0", "3"] },
      { name = "salt",              type = "enum",      values = ["abc123", "def456", "xyz789"] },
      { name = "status",            type = "int",       values = ["1", "3"] },
      { name = "task_timestamp",    type = "enum",      values = ["2024-01-01 00:00:00", "2024-06-15 12:00:00", "2024-12-31 23:59:59"] },
      { name = "timestamp",         type = "timestamp" },
      { name = "type",              type = "int",       values = ["1", "5"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # note
  # ---------------------------------------------------------------------------
  note = {
    columns = [
      { name = "actor_id",        type = "int",       values = ["1", "50"] },
      { name = "conversation_id", type = "int",       values = ["1", "100000"] },
      { name = "load_ts",         type = "timestamp" },
      { name = "note",            type = "enum",      values = ["Synthetic note - test data.", "Test supervisor note.", "Risk flagged for follow-up."] },
      { name = "recipient_id",    type = "int",       values = ["1", "50"] },
      { name = "task_timestamp",  type = "enum",      values = ["2024-01-01 00:00:00", "2024-06-15 12:00:00", "2024-12-31 23:59:59"] },
      { name = "timestamp",       type = "timestamp" },
      { name = "transfer_id",     type = "int",       values = ["1", "1000"] },
      { name = "type",            type = "enum",      values = ["transfer-acknowledgement", "supervisor", "system"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # reporting_log_value
  # ---------------------------------------------------------------------------
  reporting_log_value = {
    columns = [
      { name = "group_number",   type = "int",       values = ["1", "100"] },
      { name = "load_ts",        type = "timestamp" },
      { name = "log_id",         type = "int",       values = ["1", "100"] },
      { name = "question_id",    type = "int",       values = ["1", "50"] },
      { name = "task_timestamp", type = "enum",      values = ["2024-01-01 00:00:00", "2024-06-15 12:00:00", "2024-12-31 23:59:59"] },
      { name = "timestamp",      type = "timestamp" },
      { name = "value",          type = "enum",      values = ["true", "false", "1", "0"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # search_term  (no id col — conversation_id is PK; wide range avoids duplicate key)
  # ---------------------------------------------------------------------------
  search_term = {
    columns = [
      { name = "conversation_id", type = "int",       values = ["1", "1000000"] },
      { name = "index_text",      type = "enum",      values = ["test", "hello world", "support needed", "need help"] },
      { name = "load_ts",         type = "timestamp" },
      { name = "task_timestamp",  type = "enum",      values = ["2024-01-01 00:00:00", "2024-06-15 12:00:00", "2024-12-31 23:59:59"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # survey_value  (composite PK survey_id+question_id — wide ranges)
  # ---------------------------------------------------------------------------
  survey_value = {
    columns = [
      { name = "last_edit_time", type = "timestamp" },
      { name = "load_ts",        type = "timestamp" },
      { name = "question_id",    type = "int",       values = ["1", "100"] },
      { name = "survey_id",      type = "int",       values = ["1", "1000"] },
      { name = "task_timestamp", type = "enum",      values = ["2024-01-01 00:00:00", "2024-06-15 12:00:00", "2024-12-31 23:59:59"] },
      { name = "value",          type = "enum",      values = ["1", "2", "3", "4", "5"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # texter_survey_response_value
  # ---------------------------------------------------------------------------
  texter_survey_response_value = {
    columns = [
      { name = "extension_id",   type = "int",       values = ["1", "1000"] },
      { name = "load_ts",        type = "timestamp" },
      { name = "question_id",    type = "int",       values = ["1", "300"] },
      { name = "response_id",    type = "int",       values = ["1", "10000000"] },
      { name = "task_timestamp", type = "enum",      values = ["2024-01-01 00:00:00", "2024-06-15 12:00:00", "2024-12-31 23:59:59"] },
      { name = "value",          type = "enum",      values = ["More confident", "More hopeful", "Less alone", "Less depressed", "41"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # user  (email/username/okta_id use raw expressions for uniqueness)
  # ---------------------------------------------------------------------------
  user = {
    columns = [
      { name = "action_order",                   type = "enum",      values = ["1", "2", "3"] },
      { name = "actor_id",                       type = "int",       values = ["1", "1000"] },
      { name = "avatar_last_updated",            type = "int",       values = ["0", "9999999999"] },
      { name = "avatar_uploaded",                type = "int",       values = ["0", "1"] },
      { name = "beta_features_raw",              type = "enum",      values = ["[]", "{}", "null"] },
      { name = "can_receive_email",              type = "int",       values = ["0", "1"] },
      { name = "capacity",                       type = "int",       values = ["1", "5"] },
      { name = "coach_id",                       type = "int",       values = ["1", "50"] },
      { name = "confirmation_token",             type = "raw",       values = ["uuid_v4()"] },
      { name = "counselorLevel",                 type = "int",       values = ["1", "5"] },
      { name = "counselorYears",                 type = "int",       values = ["0", "20"] },
      { name = "created_on",                     type = "timestamp" },
      { name = "createdby_id",                   type = "int",       values = ["1", "50"] },
      { name = "credentials_expire_at",          type = "timestamp" },
      { name = "credentials_expired",            type = "int",       values = ["0", "1"] },
      { name = "email",                          type = "raw",       values = ["\"synth-\" + uuid_v4() + \"@synthetic.test\""] },
      { name = "email_canonical",                type = "raw",       values = ["\"synth-\" + uuid_v4() + \"@synthetic.test\""] },
      { name = "email_primary",                  type = "raw",       values = ["\"synth-\" + uuid_v4() + \"@synthetic.test\""] },
      { name = "enabled",                        type = "int",       values = ["0", "1"] },
      { name = "expired",                        type = "int",       values = ["0", "1"] },
      { name = "expires_at",                     type = "timestamp" },
      { name = "firstName",                      type = "enum",      values = ["SynthFirst1", "SynthFirst2", "SynthFirst3", "SynthFirst4"] },
      { name = "initial_supervisees_assigned",   type = "int",       values = ["0", "1"] },
      { name = "is_in_peer_support",             type = "int",       values = ["0", "1"] },
      { name = "is_practicum_student",           type = "int",       values = ["0", "1"] },
      { name = "isCounselorDisplayedAsStaff",    type = "int",       values = ["0", "1"] },
      { name = "land_line",                      type = "enum",      values = ["+12125550100", "+13105550199", "+16175550123"] },
      { name = "last_login",                     type = "timestamp" },
      { name = "last_seen_online_at",            type = "timestamp" },
      { name = "lastName",                       type = "enum",      values = ["SynthLast1", "SynthLast2", "SynthLast3"] },
      { name = "lastReleaseNotesRead_id",        type = "int",       values = ["1", "200"] },
      { name = "load_ts",                        type = "timestamp" },
      { name = "locked",                         type = "int",       values = ["0", "1"] },
      { name = "mobile_phone",                   type = "enum",      values = ["+12125550100", "+13105550199", "+16175550123"] },
      { name = "newbie",                         type = "int",       values = ["0", "1"] },
      { name = "okta_id",                        type = "raw",       values = ["\"OKTA-ID-NOT-FOUND-FOR-USER-\" + string(random_int(min: 10000, max: 999999))"] },
      { name = "online",                         type = "int",       values = ["0", "1"] },
      { name = "org_id",                         type = "int",       values = ["1", "3"] },
      { name = "password",                       type = "enum",      values = ["dGVzdF9wYXNzd29yZF9oYXNo"] },
      { name = "password_changed_on",            type = "timestamp" },
      { name = "password_requested_at",          type = "timestamp" },
      { name = "roles",                          type = "raw",       values = ["`a:0:{}`"] },
      { name = "salt",                           type = "enum",      values = ["synth00000000000000000000000000a"] },
      { name = "spike_form_url",                 type = "enum",      values = ["https://forms.example.com/spike1", "https://forms.example.com/spike2"] },
      { name = "status_message",                 type = "enum",      values = ["Available", "Busy", "Away"] },
      { name = "supervisor_id",                  type = "int",       values = ["1", "50"] },
      { name = "supervisorMode",                 type = "int",       values = ["0", "1"] },
      { name = "task_timestamp",                 type = "enum",      values = ["2024-01-01 00:00:00", "2024-06-15 12:00:00", "2024-12-31 23:59:59"] },
      { name = "trainer",                        type = "int",       values = ["0", "1"] },
      { name = "two_factor_auth_type",           type = "enum",      values = ["sms", "email", "totp"] },
      { name = "two_factor_code",                type = "int",       values = ["100000", "999999"] },
      { name = "two_factor_code_expires",        type = "timestamp" },
      { name = "user_profile_id",                type = "int",       values = ["1", "10000"] },
      { name = "username",                       type = "raw",       values = ["\"synth-\" + uuid_v4() + \"@synthetic.test\""] },
      { name = "username_canonical",             type = "raw",       values = ["\"synth-\" + uuid_v4() + \"@synthetic.test\""] },
    ]
  }

  # ---------------------------------------------------------------------------
  # user_profile_value
  # ---------------------------------------------------------------------------
  user_profile_value = {
    columns = [
      { name = "load_ts",               type = "timestamp" },
      { name = "task_timestamp",        type = "enum",      values = ["2024-01-01 00:00:00", "2024-06-15 12:00:00", "2024-12-31 23:59:59"] },
      { name = "time_last_edited",      type = "timestamp" },
      { name = "user_profile_field_id", type = "int",       values = ["1", "50"] },
      { name = "user_profile_id",       type = "int",       values = ["1", "1000"] },
      { name = "value",                 type = "enum",      values = ["", "1", "0", "test value"] },
    ]
  }
}

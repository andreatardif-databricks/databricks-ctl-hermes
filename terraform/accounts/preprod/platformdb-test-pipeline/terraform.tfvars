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
  "supervisor_assignment_log"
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
redpanda_pipeline_state  = "running" # start in stopped state for safety; manually start after deployment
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
      { name = "conversation_rating", type = "int", values = ["0", "5"] },
      { name = "engaged", type = "int", values = ["0", "1"] },
      { name = "handled", type = "int", values = ["0", "1"] },
      { name = "is_ceded", type = "int", values = ["0", "1"] },
      { name = "is_risk_assessed", type = "int", values = ["0", "1"] },
      { name = "keyword", type = "raw", values = ["fake(\"word\")"] },
      { name = "language", type = "enum", values = ["en", "es"] },
      { name = "num_wait_time_notifications", type = "int", values = ["0", "10"] },
      { name = "priority", type = "int", values = ["0", "3"] },
      { name = "startTime", type = "timestamp" },
      { name = "state", type = "enum", values = ["active", "closed", "secured"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # escalation
  # ---------------------------------------------------------------------------
  escalation = {
    columns = [
      { name = "additional_information", type = "raw", values = ["fake(\"sentence\")"] },
      { name = "created", type = "timestamp" },
      { name = "eject_user", type = "int", values = ["0", "1"] },
      { name = "feedback_provided", type = "int", values = ["0", "1"] },
      { name = "is_deleted", type = "int", values = ["0", "1"] },
      { name = "updated", type = "timestamp" },
    ]
  }

  # ---------------------------------------------------------------------------
  # good_egg
  # ---------------------------------------------------------------------------
  good_egg = {
    columns = [
      { name = "created", type = "timestamp" },
      { name = "example_good_egg_id", type = "int", values = ["1", "1000"] },
      { name = "message", type = "raw", values = ["fake(\"sentence\")"] },
      { name = "updated", type = "timestamp" },
    ]
  }

  # ---------------------------------------------------------------------------
  # message
  # ---------------------------------------------------------------------------
  message = {
    columns = [
      { name = "delivery_error", type = "enum", values = ["timeout", "delivery_failed", "unknown_error"] },
      { name = "media_mimetype", type = "enum", values = ["image/jpeg", "image/png", "application/pdf"] },
      { name = "media_uri", type = "raw", values = ["fake(\"url\")"] },
      { name = "message", type = "raw", values = ["fake(\"sentence\")"] },
      { name = "remote_message_id", type = "raw", values = ["fake(\"uuid_hyphenated\")"] },
      { name = "retries", type = "int", values = ["0", "3"] },
      { name = "salt", type = "raw", values = ["fake(\"uuid_digit\")"] },
      { name = "status", type = "int", values = ["1", "3"] },
      { name = "timestamp", type = "timestamp" },
      { name = "type", type = "int", values = ["1", "5"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # note
  # ---------------------------------------------------------------------------
  note = {
    columns = [
      { name = "note", type = "raw", values = ["fake(\"sentence\")"] },
      { name = "timestamp", type = "timestamp" },
      { name = "type", type = "enum", values = ["transfer-acknowledgement", "supervisor", "system"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # reporting_log_value
  # ---------------------------------------------------------------------------
  reporting_log_value = {
    columns = [
      { name = "group_number", type = "int", values = ["1", "100"] },
      { name = "timestamp", type = "timestamp" },
      { name = "value", type = "enum", values = ["true", "false", "1", "0"] },
    ]
  }


  # ---------------------------------------------------------------------------
  # texter_survey_response_value
  # ---------------------------------------------------------------------------
  texter_survey_response_value = {
    columns = [
      { name = "value", type = "enum", values = ["More confident", "More hopeful", "Less alone", "Less depressed", "41"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # user  (email/username/okta_id use raw expressions for uniqueness)
  # ---------------------------------------------------------------------------
  user = {
    columns = [
      { name = "action_order", type = "enum", values = ["1", "2", "3"] },
      { name = "avatar_last_updated", type = "int", values = ["0", "9999999999"] },
      { name = "avatar_uploaded", type = "int", values = ["0", "1"] },
      { name = "beta_features_raw", type = "enum", values = ["[]", "{}", "null"] },
      { name = "can_receive_email", type = "int", values = ["0", "1"] },
      { name = "capacity", type = "int", values = ["1", "5"] },
      { name = "confirmation_token", type = "raw", values = ["uuid_v4()"] },
      { name = "counselorLevel", type = "int", values = ["1", "5"] },
      { name = "counselorYears", type = "int", values = ["0", "20"] },
      { name = "created_on", type = "timestamp" },
      { name = "credentials_expire_at", type = "timestamp" },
      { name = "credentials_expired", type = "int", values = ["0", "1"] },
      { name = "email", type = "raw", values = ["fake(\"email\")"] },
      { name = "email_canonical", type = "raw", values = ["fake(\"email\")"] },
      { name = "email_primary", type = "raw", values = ["fake(\"email\")"] },
      { name = "enabled", type = "int", values = ["0", "1"] },
      { name = "expired", type = "int", values = ["0", "1"] },
      { name = "expires_at", type = "timestamp" },
      { name = "firstName", type = "raw", values = ["fake(\"first_name\")"] },
      { name = "initial_supervisees_assigned", type = "int", values = ["0", "1"] },
      { name = "is_in_peer_support", type = "int", values = ["0", "1"] },
      { name = "is_practicum_student", type = "int", values = ["0", "1"] },
      { name = "isCounselorDisplayedAsStaff", type = "int", values = ["0", "1"] },
      { name = "land_line", type = "raw", values = ["fake(\"e164_phone_number\")"] },
      { name = "last_login", type = "timestamp" },
      { name = "last_seen_online_at", type = "timestamp" },
      { name = "lastName", type = "raw", values = ["fake(\"last_name\")"] },
      { name = "locked", type = "int", values = ["0", "1"] },
      { name = "mobile_phone", type = "raw", values = ["fake(\"e164_phone_number\")"] },
      { name = "newbie", type = "int", values = ["0", "1"] },
      { name = "online", type = "int", values = ["0", "1"] },
      { name = "password", type = "raw", values = ["fake(\"password\")"] },
      { name = "password_changed_on", type = "timestamp" },
      { name = "password_requested_at", type = "timestamp" },
      { name = "roles", type = "raw", values = ["\"a:0:{}\""] },
      { name = "salt", type = "enum", values = ["synth00000000000000000000000000a"] },
      { name = "spike_form_url", type = "raw", values = ["fake(\"url\")"] },
      { name = "status_message", type = "enum", values = ["Available", "Busy", "Away"] },
      { name = "supervisorMode", type = "int", values = ["0", "1"] },
      { name = "trainer", type = "int", values = ["0", "1"] },
      { name = "two_factor_auth_type", type = "enum", values = ["sms", "email", "totp"] },
      { name = "two_factor_code", type = "int", values = ["100000", "999999"] },
      { name = "two_factor_code_expires", type = "timestamp" },
      { name = "username", type = "raw", values = ["fake(\"username\")"] },
      { name = "username_canonical", type = "raw", values = ["fake(\"username\")"] },
    ]
  }

  # ---------------------------------------------------------------------------
  # user_profile_value
  # ---------------------------------------------------------------------------
  user_profile_value = {
    columns = [
      { name = "time_last_edited", type = "timestamp" },
      { name = "user_profile_field_id", type = "int", values = ["1", "50"] },
      { name = "user_profile_id", type = "int", values = ["1", "1000"] },
      { name = "value", type = "enum", values = ["", "1", "0", "test value"] },
    ]
  }
}

# ==============================================================================
# VRD / NON-VRD TABLE CLASSIFICATION
# ==============================================================================
#
# VRD tables    → 1 dedicated pipeline per table, independent binlog checkpoint
# Non-VRD tables → 1 shared pipeline, shared binlog checkpoint
#
# Any table requiring Private AI scrubbing must live in the VRD list.
# Adding a new table to mysql_non_vrd_tables will trigger a full re-snapshot
# of all non-VRD tables (single shared checkpoint limitation).
# ==============================================================================

mysql_vrd_tables = [
  "actor",
  "conversation",
  "good_egg",
  "message",
  "note",
  "reporting_log_value",
  "search_term",
  "survey_value",
  "texter_survey_response_value",
  "user",
  "user_profile_value",
]

mysql_non_vrd_tables = [
  "action_item",
  "action_item_read_log",
  "actor_conversations",
  "actor_flag",
  "actor_name",
  "area_codes",
  "audit_associations",
  "audit_logs",
  "auto_message_bot",
  "auto_message_bot_conversation",
  "auto_message_bot_node",
  "auto_message_bot_node_transition",
  "auto_message_bot_selection_strategy",
  "automated_message_log_entry",
  "ban",
  "ban_event",
  "behavior",
  "beta_group",
  "beta_member",
  "coach_feedback",
  "contact_form_response",
  "contact_form_submission",
  "conversation_feedback",
  "conversation_feedback_note_flag",
  "conversation_flag",
  "conversation_language_state",
  "conversation_metadata",
  "conversation_notification",
  "conversation_participation",
  "conversation_queue",
  "conversation_request",
  "conversation_risk_assessment_log",
  "conversation_space",
  "conversation_space_sequence",
  "conversation_star",
  "conversation_state_log",
  "conversation_topic",
  "delayed_job",
  "direct_message",
  "doctrine_migration_versions",
  "escalation",
  "escalation_behavior",
  "escalation_skill",
  "escalation_type",
  "example_good_egg",
  "example_response",
  "example_response_message_usages",
  "example_response_order",
  "example_response_tag",
  "example_response_tags",
  "export_job",
  "feedback_comment",
  "flag",
  "flag_entries",
  "form",
  "form_option",
  "form_question",
  "good_egg_type",
  "high_impacter_change",
  "intrado_authentication",
  "keyword",
  "level_change",
  "login",
  "management_plan",
  "message_referral_usage",
  "message_tag",
  "message_triage_response",
  "note_actor",
  "note_message",
  "number_request",
  "policy",
  "policy_agreement",
  "policy_option",
  "preference",
  "profile",
  "profile_field",
  "profile_value",
  "psap",
  "psap_communities",
  "psap_community",
  "queue_doodles",
  "queue_level",
  "queue_observation",
  "queue_observation_capacity",
  "referral",
  "referral_contact_detail",
  "referral_contact_point",
  "referral_taxonomies",
  "release_note_step",
  "release_notes",
  "reporting_log",
  "reporting_log_note",
  "reporting_log_question",
  "scrub_request",
  "session",
  "setting",
  "skill",
  "sms_pre_survey_988",
  "sso_id_entry",
  "supervisor_assignment_log",
  "supervisor_mode_log",
  "survey",
  "survey_question",
  "survey_question_dependency",
  "tag",
  "term",
  "texter_feedback",
  "texter_feedback_counselors",
  "texter_feedback_redaction",
  "texter_note",
  "texter_survey_response",
  "texter_survey_response_value_extension",
  "transfer",
  "TransferRequest",
  "two_factor_cookie",
  "user_contact_info",
  "user_language",
  "user_preference",
  "user_profile",
  "user_profile_field",
  "user_profile_section",
  "warning",
]

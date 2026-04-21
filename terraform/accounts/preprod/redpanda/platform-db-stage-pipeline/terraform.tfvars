# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"
workspace    = "us-staging-platformdb"

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project     = "hermes"
  Environment = "preprod"
  Region      = "us-east-1"
  ManagedBy   = "terraform"
  Component   = "redpanda-cdc-pipeline"
  Purpose     = "us-staging-platformdb-cdc-to-s3"
}

# ------------------------------------------------------------------------------
# MySQL Source Configuration (IAM auth)
# ------------------------------------------------------------------------------
# IAM role created by DBA 2026-04-20 (not managed by Terraform).
# DSN format for IAM auth: user:@tcp(endpoint:port)/db?allowCleartextPasswords=1&tls=skip-verify
# allowCleartextPasswords=1 is required for RDS IAM auth (token is sent as cleartext password)
# ⚠️  Manually create Redpanda secret MYSQL_DSN_PLATFORM_STAGE before starting pipeline:
#     redpanda_cdc_ro:@tcp(platform-db-us-east-1-stage.cluster-cjy5x3gta8yc.us-east-1.rds.amazonaws.com:3306)/ctl_from_prod?allowCleartextPasswords=1&tls=skip-verify

mysql_aws_endpoint    = "platform-db-us-east-1-stage.cluster-cjy5x3gta8yc.us-east-1.rds.amazonaws.com:3306"
mysql_iam_role_arn    = "arn:aws:iam::092841053073:role/us-staging-platformdb-redpanda-cdc-iam"
mysql_database        = "ctl_from_prod"
mysql_dsn_secret_name = "MYSQL_DSN_PLATFORM_STAGE"

# ==============================================================================
# VRD / NON-VRD TABLE CLASSIFICATION
# ==============================================================================
#
# VRD tables     → 1 dedicated pipeline per table, independent binlog checkpoint
# Non-VRD tables → 1 shared pipeline, shared binlog checkpoint
#
# Any table requiring Private AI scrubbing must live in the VRD list.
# Adding a new table to platformdb_non_vrd_tables will trigger a full re-snapshot
# of all non-VRD tables (single shared checkpoint limitation).
# ==============================================================================

platformdb_vrd_tables = [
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

platformdb_non_vrd_tables = [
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

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
# Writes to the ctl-stage bucket under ctl-stage/platform-db-stage/.
# The ctl-stage IAM user policy covers ctl-stage* so no separate IAM user needed.
redpanda_s3_bucket      = "hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw"
redpanda_s3_path_prefix = "ctl-stage/platform-db-stage/"

# ------------------------------------------------------------------------------
# S3 Credentials (Redpanda secret store key names)
# ------------------------------------------------------------------------------
# Shares the ctl-stage IAM user created by terraform/accounts/preprod/ctl-stage/redpanda_pipeline.tf.
# Credentials are stored in AWS Secrets Manager under redpanda/iam-users/hermes-preprod-us-east-1-ctl-stage-redpanda-s3-pipeline/
# and must be manually added to the Redpanda Cloud secret store as AWS_ACCESS_KEY_ID_CTL_STAGE / AWS_SECRET_ACCESS_KEY_CTL_STAGE.
aws_access_key_id_secret_name     = "AWS_ACCESS_KEY_ID_CTL_STAGE"
aws_secret_access_key_secret_name = "AWS_SECRET_ACCESS_KEY_CTL_STAGE"

# ------------------------------------------------------------------------------
# Batching / Performance Configuration
# ------------------------------------------------------------------------------
redpanda_s3_batching_count       = 50000
redpanda_s3_batching_period      = "60s"
redpanda_s3_batching_byte_size   = 134217728 # 128 MB
redpanda_checkpoint_limit        = 75000
redpanda_snapshot_max_batch_size = 50000

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_state  = "stopped" # start manually after verifying secrets
redpanda_pipeline_memory = "2G"
redpanda_pipeline_cpu    = "1"
redpanda_allow_deletion  = true

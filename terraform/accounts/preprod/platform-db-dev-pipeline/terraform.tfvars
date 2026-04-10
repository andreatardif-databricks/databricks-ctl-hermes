# ==============================================================================
# PLATFORM DB DEV CDC PIPELINE
# ==============================================================================
# CDC pipeline for the message table from platform-db-us-east-1-dev
# (us-staging account, 092841053073) using RDS IAM auth.
#
# Cross-account IAM role in us-staging generates RDS auth tokens -
# no static MySQL password needed.

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"
workspace    = "platform-db-dev"

common_tags = {
  Project     = "hermes"
  Environment = "preprod"
  Region      = "us-east-1"
  ManagedBy   = "terraform"
  Component   = "redpanda-cdc-pipeline"
  Purpose     = "platform-db-dev-cdc-to-s3"
}

# ------------------------------------------------------------------------------
# MySQL Source Configuration (IAM auth)
# ------------------------------------------------------------------------------
mysql_aws_endpoint    = "platform-db-us-east-1-dev.cluster-cjy5x3gta8yc.us-east-1.rds.amazonaws.com:3306"
mysql_iam_role_arn    = "arn:aws:iam::092841053073:role/hermes-us-staging-us-east-1-platform-db-dev-redpanda-cdc-iam"
mysql_database        = "ctl"
mysql_dsn_secret_name = "MYSQL_DSN_PLATFORM_DEV"

# Reuse existing ctl-dev S3 credentials already in Redpanda secret store
aws_access_key_id_secret_name     = "AWS_ACCESS_KEY_ID_CTL_DEV"
aws_secret_access_key_secret_name = "AWS_SECRET_ACCESS_KEY_CTL_DEV"

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
redpanda_s3_bucket      = "hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw"
redpanda_s3_path_prefix = "ctl-dev-cdc/platform-db-dev/"

redpanda_s3_batching_count       = 50000
redpanda_s3_batching_period      = "60s"
redpanda_s3_batching_byte_size   = 134217728 # 128 MB
redpanda_checkpoint_limit        = 75000
redpanda_snapshot_max_batch_size = 50000

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_state  = "stopped" # start stopped; manually start after verifying secrets
redpanda_pipeline_memory = "2G"
redpanda_pipeline_cpu    = "1"
redpanda_allow_deletion  = true

# ==============================================================================
# VRD / NON-VRD TABLE CLASSIFICATION
# ==============================================================================
#
# VRD tables     → 1 dedicated pipeline per table, independent binlog checkpoint
# Non-VRD tables → 1 shared pipeline, shared binlog checkpoint
#
# Any table requiring Private AI scrubbing must live in the VRD list.
# Adding a new table to mysql_non_vrd_tables will trigger a full re-snapshot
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

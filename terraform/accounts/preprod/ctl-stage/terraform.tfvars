# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"
workspace    = "ctl-stage"

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project             = "hermes"
  Environment         = "preprod"
  Region              = "us-east-1"
  DatabricksWorkspace = "ctl-stage"
  ManagedBy           = "terraform"
  Component           = "redpanda-cdc-pipeline"
  Purpose             = "chimera-cdc-to-s3"
}

# ------------------------------------------------------------------------------
# PostgreSQL Source Configuration
# ------------------------------------------------------------------------------
postgres_tables = [
  "follow_ups_api",
  "follow_ups_ctl",
  "follow_ups_facade",
  "follow_ups_jobs",
  "follow_ups_sampleaff1",
  "feedback_api",
  "feedback_ctl",
  "feedback_facade",
  "feedback_jobs",
  "feedback_sampleaff1",
  "follow_up_attempts_api",
  "follow_up_attempts_ctl",
  "follow_up_attempts_facade",
  "follow_up_attempts_jobs",
  "follow_up_attempts_sampleaff1",
  "follow_up_prompts_api",
  "follow_up_prompts_ctl",
  "follow_up_prompts_facade",
  "follow_up_prompts_jobs",
  "follow_up_prompts_sampleaff1",
  "forms_api",
  "forms_ctl",
  "forms_facade",
  "forms_jobs",
  "forms_sampleaff1",
]
postgres_slot_name        = "redpanda_stage_slot"
postgres_publication_name = "redpanda_stage_pub"
postgres_snapshot_mode    = "initial"

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
# Stage environment writes to hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw bucket
redpanda_s3_bucket          = "hermes-preprod-us-east-1-ctl-stage-redpanda-ingest-raw"
redpanda_s3_path_prefix     = "ctl-stage-cdc/"
redpanda_s3_batching_count  = 1000
redpanda_s3_batching_period = "60s"
redpanda_s3_batching_size   = 10485760 # 10MB

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_name   = "hermes-preprod-us-east-1-ctl-stage-chimera-cdc-pipeline"
redpanda_pipeline_state  = "stopped" # Start as stopped for safety
redpanda_pipeline_memory = "2Gi"
redpanda_pipeline_cpu    = "1000m"
redpanda_allow_deletion  = false # Stage environment - be careful

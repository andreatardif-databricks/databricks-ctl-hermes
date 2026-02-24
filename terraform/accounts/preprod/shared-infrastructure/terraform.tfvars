# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"

# ==============================================================================
# DATABRICKS WORKSPACE CONFIGURATION
# ==============================================================================

databricks_workspace_ctl_dev   = "ctl-dev"
databricks_workspace_ctl_stage = "ctl-stage"

# ==============================================================================
# CONVERSATION SIMULATOR API GATEWAY CONFIGURATION
# ==============================================================================

workspace_name = "ctl-dev"

# ==============================================================================
# API GATEWAY STAGES
# ==============================================================================
# Statically defined until Lambda is migrated from wakanda to hermes repo
# TODO: lift and shift lambda from wakanda to hermes -> https://crisistextline.atlassian.net/browse/DATA-1636
stages = {
  dev = {
    description = "Development stage for Conversation Simulator API"
    # Execution logging - verbose for dev
    logging_level      = "INFO"
    data_trace_enabled = true
    metrics_enabled    = true
  }
}

# ==============================================================================
# DATADOG LOG FORWARDING
# ==============================================================================
# Forwarder Lambda deployed via terraform-root-modules (essential module)
# Naming convention: ${account_name}-datadog-logs-forwarder
datadog_forwarder_name = "preprod-datadog-logs-forwarder"

# ==============================================================================
# DATABRICKS INSTANCE PROFILE
# ==============================================================================
# ctl-databricks account: 135624721198
ctl_dev_instance_profile_arn = "arn:aws:iam::135624721198:instance-profile/hermes-preprod-ctl-dev-ingestion-instance-profile"

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project     = "hermes"
  Environment = "preprod"
  ManagedBy   = "terraform"
  Component   = "convosim-api"
  Purpose     = "lambda-function-url-proxy"
}

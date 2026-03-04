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
# DATABRICKS UNITY CATALOG
# ==============================================================================
# ctl-databricks account: 135624721198
# Role created in: ctl-databricks/shared-infrastructure (uc_storage_credential_redpanda_preprod)
ctl_dev_uc_storage_credential_role_arn = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda-preprod"

# us-staging account: 092841053073
# Role created in: us-staging/shared-infrastructure (uc_storage_credential_redpanda_preprod_stage)
ctl_stage_uc_storage_credential_role_arn = "arn:aws:iam::092841053073:role/databricks-uc-storage-credential-redpanda-preprod-stage"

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

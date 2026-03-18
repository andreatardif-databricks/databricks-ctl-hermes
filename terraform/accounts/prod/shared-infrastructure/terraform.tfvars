# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "prod"
aws_region   = "us-east-1"

# ==============================================================================
# DATABRICKS WORKSPACE CONFIGURATION
# ==============================================================================

databricks_workspace_ctl_prod = "ctl-prod"

# ==============================================================================
# DATABRICKS UNITY CATALOG
# ==============================================================================
# ctl-databricks account: 135624721198
# Role created in: ctl-databricks/shared-infrastructure
ctl_prod_uc_storage_credential_role_arn = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda-prod"

# ==============================================================================
# CONVERSATION SIMULATOR API GATEWAY CONFIGURATION
# ==============================================================================

workspace_name = "ctl-prod"

# ==============================================================================
# API GATEWAY STAGES
# ==============================================================================

stages = {
  prod = {
    description        = "Production stage for Conversation Simulator API"
    logging_level      = "ERROR"
    data_trace_enabled = false
    metrics_enabled    = true
  }
}

# ==============================================================================
# DATADOG LOG FORWARDING
# ==============================================================================
# Forwarder Lambda deployed via terraform-root-modules (essential module)
# Naming convention: ${account_name}-datadog-logs-forwarder
datadog_forwarder_name = "prod-datadog-logs-forwarder"

# ==============================================================================
# COMMON TAGS
# ==============================================================================

common_tags = {
  Project     = "hermes"
  Environment = "prod"
  ManagedBy   = "terraform"
}

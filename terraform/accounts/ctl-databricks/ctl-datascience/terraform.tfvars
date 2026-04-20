# terraform/accounts/ctl-databricks/ctl-datascience/terraform.tfvars

# ==============================================================================
# RESEARCH & IMPACT BACKUP CONFIGURATION
# ==============================================================================

# Databricks instance profile ARN for write access to backup bucket
databricks_instance_profile_arn = "arn:aws:iam::135624721198:instance-profile/shared/ctl-datascience-us-east-1-base"

# ==============================================================================
# SERVING ENDPOINT API ACCESS
# ==============================================================================
# To add a new service principal, just add an entry to this map.
# Each entry creates: service principal + OBO token + endpoint permissions

workspace_name = "ctl-datascience"

serving_endpoint_access = {
  # Lambda API Router access for message_monitoring_llm endpoint
  # Used by dev lambda (ctl-dev) to access message_monitoring_llm in ctl-datascience workspace
  # Token stored at: /databricks/ctl-datascience/api-router/token
  api-router = {
    endpoints = [
      "message_monitoring_llm"
    ]
    token_comment = "Lambda API Router access for message_monitoring_llm serving endpoint"
  }
}

# Group permissions for serving endpoints
# Allows groups to access endpoints without creating service principals
serving_endpoint_group_permissions = {
  data_science_team = {
    group_name = "databricks-ctl-datascience-us-east-1-data-science"
    endpoints = [
      "conversation_monitoring",
      "summary",
      "texter_simulator",
      "message_monitoring",
      "texter_simulator_training",
      "texter_simulator_staging"
    ]
    permission_level = "CAN_MANAGE"
  }

  # Reconciles existing drift: data-eng group already has CAN_MANAGE on
  # message_monitoring_llm in Databricks; declaring it here keeps terraform
  # from wiping it on apply. Broader permissions audit tracked in DATA-2099.
  data_eng_team = {
    group_name = "databricks-ctl-datascience-us-east-1-data-eng"
    endpoints = [
      "message_monitoring_llm"
    ]
    permission_level = "CAN_MANAGE"
  }
}

# ==============================================================================
# COMMON CONFIGURATION
# ==============================================================================

common_tags = {
  Project     = "hermes"
  Environment = "ctl-databricks"
  ManagedBy   = "terraform"
  Component   = "ctl-datascience"
}

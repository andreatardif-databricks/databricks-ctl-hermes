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
  guided_simulations = {
    endpoints = [
      "conversation_monitoring",
      "summary",
      "texter_simulator",
      "message_monitoring",
      "texter_simulator_training",
      "texter_simulator_staging"
    ]
    token_comment = "Guided Simulations API access for serving endpoints"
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

# ==============================================================================
# CLUSTER POLICY TAGS
# ==============================================================================
allowed_teams      = ["ds-data-engineering", "ds-data-science", "ds-research-impact", "ds-platform-admin"]
allowed_affiliates = [""] # TODO: Add allowed affiliates
allowed_envs       = ["dev", "staging", "prod"]
allowed_products   = [""] # TODO: Add allowed products

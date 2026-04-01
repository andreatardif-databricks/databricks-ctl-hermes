# ==============================================================================
# SERVING ENDPOINT PERMISSIONS - CTL-PROD
# ==============================================================================
# Single authoritative owner of databricks_permissions for serving endpoints
# in the ctl-prod workspace. Consumers add their SPs to the group via
# databricks_group_member (non-authoritative) in their own state.
#
# Related: DATA-1940 - Group-based access control for serving endpoints
# ==============================================================================

# ------------------------------------------------------------------------------
# Databricks Group - Endpoint Consumers
# ------------------------------------------------------------------------------
# SPs that need CAN_QUERY on serving endpoints are added to this group.
# Each consuming Terraform state adds its own SP via databricks_group_member.

resource "databricks_group" "convosim_endpoint_consumers" {
  display_name = "convosim-endpoint-consumers"
}

# ==============================================================================
# MESSAGE MONITORING LLM SERVING ENDPOINT
# ==============================================================================
# Creates the message_monitoring_llm serving endpoint in ctl-prod workspace
# Data Science can update model versions via Databricks UI (lifecycle ignore_changes)

module "message_monitoring_endpoint" {
  source = "../../../modules/databricks/serving-endpoint"

  # Enable endpoint creation mode
  create_endpoint = true
  endpoint_name   = "message_monitoring_llm"
  environment     = var.environment
  workspace       = var.workspace
  customer        = var.customer

  served_models = [
    {
      name                       = "message_monitoring_llm"
      entity_name                = "ctl_prod_presentation.served_models.message_monitoring_llm"
      entity_version             = "1" # Initial version - DS can update via UI
      workload_size              = "Small"
      workload_type              = "GPU_XLARGE_8"
      min_provisioned_throughput = 19000 # Match max to keep endpoint running 24/7
      max_provisioned_throughput = 19000
      scale_to_zero_enabled      = false # Disable scale-to-zero to avoid first-request timeouts
      traffic_percentage         = 100
    }
  ]

  # No auto_capture_config - matching existing endpoint in ctl-datascience
  auto_capture_config = null

  # Allow Data Science to update model versions without Terraform drift
  # NOTE: Configuration changes (scale_to_zero, throughput) must be applied via Databricks UI
  # to avoid endpoint recreation. This lifecycle rule prevents Terraform drift detection.
  # 
  # ⚠️ WARNING: Do NOT change this to false - it will cause Terraform to destroy and recreate
  # the endpoint, resulting in production downtime and loss of endpoint history/metrics.
  ignore_served_models_changes = true

  # Permissions
  service_principal_id = module.message_monitoring_service_principal.application_id
  permission_level     = "CAN_MANAGE"

  additional_access_controls = [
    {
      group_name       = databricks_group.convosim_endpoint_consumers.display_name
      permission_level = "CAN_QUERY"
    },
    {
      group_name       = "databricks-ctl-prod-us-east-1-data-science"
      permission_level = "CAN_QUERY"
    },
    {
      group_name       = "databricks-ctl-prod-us-east-1-data-eng"
      permission_level = "CAN_VIEW"
    },
  ]

  # Ensure group members exist before permissions are applied.
  # databricks_permissions is authoritative — if it applies before SPs are
  # added to the group, CAN_QUERY resolves to nobody during that window.
  depends_on = [
    databricks_group_member.wakanda_sp_endpoint_access,
    databricks_group_member.texter_simulator_sp_endpoint_access,
  ]

  custom_tags = {
    service = "message-monitoring"
    model   = "message_monitoring_llm"
  }
}

# ==============================================================================
# TEXTER SIMULATOR LLM V2 - ENDPOINT PERMISSIONS
# ==============================================================================
# Permission-only mode (endpoint created by Wakanda).
# AUTHORITATIVE: replaces ALL permissions on the endpoint.
# Consumers get CAN_QUERY via group membership (non-authoritative).

module "texter_simulator_endpoint_permissions" {
  source = "../../../modules/databricks/serving-endpoint"

  create_endpoint = false
  endpoint_names  = ["texter_simulator_llm_v2"]

  group_name       = databricks_group.convosim_endpoint_consumers.display_name
  permission_level = "CAN_QUERY"

  additional_access_controls = [
    {
      group_name       = "databricks-ctl-prod-us-east-1-data-science"
      permission_level = "CAN_MANAGE"
    },
    {
      group_name       = "databricks-ctl-prod-us-east-1-data-eng"
      permission_level = "CAN_VIEW"
    },
  ]

  # Ensure group members exist before permissions are applied.
  depends_on = [
    databricks_group_member.wakanda_sp_endpoint_access,
    databricks_group_member.texter_simulator_sp_endpoint_access,
  ]
}

# ------------------------------------------------------------------------------
# Group Members - Wakanda SP (coexistence)
# ------------------------------------------------------------------------------
# Remove after Wakanda Lambda decommission.

data "databricks_service_principal" "wakanda_convosim_sp" {
  application_id = "5e2585cf-ca2b-45ec-8271-88245a1c8b31"
}

resource "databricks_group_member" "wakanda_sp_endpoint_access" {
  group_id  = databricks_group.convosim_endpoint_consumers.id
  member_id = data.databricks_service_principal.wakanda_convosim_sp.id
}

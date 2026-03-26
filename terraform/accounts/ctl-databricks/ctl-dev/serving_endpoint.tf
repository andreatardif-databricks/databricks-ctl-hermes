# ==============================================================================
# SERVING ENDPOINT PERMISSIONS - CTL-DEV
# ==============================================================================
# Single authoritative owner of databricks_permissions for serving endpoints
# in the ctl-dev workspace. Consumers add their SPs to the group via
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

# ------------------------------------------------------------------------------
# Endpoint Permissions - texter_simulator_llm_v2
# ------------------------------------------------------------------------------
# AUTHORITATIVE: replaces ALL permissions on the endpoint.
# Consumers get CAN_QUERY via group membership (non-authoritative).

module "texter_simulator_endpoint_permissions" {
  source = "../../../modules/databricks/serving-endpoint"

  endpoint_names = ["texter_simulator_llm_v2"]

  group_name       = databricks_group.convosim_endpoint_consumers.display_name
  permission_level = "CAN_QUERY"

  additional_access_controls = [
    {
      group_name       = "databricks-ctl-dev-us-east-1-data-science"
      permission_level = "CAN_MANAGE"
    },
    {
      group_name       = "databricks-ctl-dev-us-east-1-data-eng"
      permission_level = "CAN_VIEW"
    },
  ]
}

# ------------------------------------------------------------------------------
# Group Members - Wakanda SP (coexistence)
# ------------------------------------------------------------------------------
# Wakanda's conversation-simulator-llm-v2 SP needs CAN_QUERY while the old
# ctl-dev Lambda (ctl-dev-us-east-1-serving_endpoint-api_router) is still in use.
# Remove after Wakanda Lambda decommission.

data "databricks_service_principal" "wakanda_convosim_sp" {
  application_id = "feef0037-4b47-4408-9296-566c241c6d64"
}

resource "databricks_group_member" "wakanda_sp_endpoint_access" {
  group_id  = databricks_group.convosim_endpoint_consumers.id
  member_id = data.databricks_service_principal.wakanda_convosim_sp.id
}

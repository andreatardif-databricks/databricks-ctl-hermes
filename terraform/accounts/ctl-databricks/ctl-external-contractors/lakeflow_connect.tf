# ==============================================================================
# CTL-DBX-LFC-POC SALESFORCE CONNECTION GRANTS (v4c principals)
# ==============================================================================
# Manages v4c principal grants on the shared ctl-dbx-lfc-poc Salesforce
# OAUTH_U2M connection (created outside of Terraform).
#
# NOTE: databricks_grants uses a replace (PUT) API. ctl-dev manages its own
# principals on this same connection. Both workspaces must be applied together
# to avoid dropping each other's grants.

module "ctl_dbx_lfc_poc" {
  source = "../../../modules/databricks/connection"

  name = "ctl-dbx-lfc-poc"

  grants_list = [
    { principal = data.databricks_group.v4c.display_name,                             privileges = ["MANAGE", "USE_CONNECTION"] },
    { principal = data.databricks_service_principal.github_actions.application_id,    privileges = ["MANAGE", "USE_CONNECTION"] }, # v4c deploy SP
    { principal = local.run_as_service_principal_application_ids["hermes"],            privileges = ["MANAGE", "USE_CONNECTION"] }, # v4c chimera run-as SP
    { principal = local.run_as_service_principal_application_ids["salesforce"],        privileges = ["MANAGE", "USE_CONNECTION"] }, # v4c salesforce run-as SP
  ]
}

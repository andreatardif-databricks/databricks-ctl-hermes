# ==============================================================================
# CTL-DEV DEVELOPMENT SERVICE PRINCIPAL
# ==============================================================================
# Creates a Databricks Service Principal with OBO token for DEVELOPMENT
# in the ctl-dev workspace

module "github_actions_service_principal" {
  source = "../../../modules/databricks/service-principal"

  service_display_name = var.service_display_name
  workspace_name       = var.workspace_name
  region               = var.region
  add_to_pat_group     = var.add_to_pat_group
  create_obo_token     = var.create_obo_token
  obo_token_comment    = var.obo_token_comment

  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [
        data.databricks_group.data_eng.acl_principal_id,
        data.databricks_service_principal.github_actions_sp.acl_principal_id
      ]
    }
  ]

  # No need for run_as_service_principal_ids
  # The databricks_access_control_rule_set above already grants github_actions_sp
  # permission to use this SP (hermes-development) as run_as
  run_as_service_principal_ids = []
}

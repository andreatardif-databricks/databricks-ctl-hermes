# ==============================================================================
# CTL-DEV GITHUB ACTIONS SERVICE PRINCIPAL
# ==============================================================================
# Creates a Databricks Service Principal with OBO token for GitHub Actions
# in the ctl-dev workspace

# Get the run_as service principal used in databricks.yml
data "databricks_service_principal" "run_as_sp" {
  display_name = "ctl-dev-us-east-1-github-actions"
}

module "github_actions_service_principal" {
  source = "../../../modules/databricks-service-principal"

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
        data.databricks_service_principal.run_as_sp.acl_principal_id
      ]
    }
  ]
}

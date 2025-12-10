# ==============================================================================
# CTL-EXTERNAL-CONTRACTORS GITHUB ACTIONS SERVICE PRINCIPAL
# ==============================================================================
# Creates a Databricks Service Principal with OBO token for GitHub Actions
# in the ctl-external-contractors workspace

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
        data.databricks_service_principal.run_as_sp.acl_principal_id
      ]
    }
  ]
}

# Grant GitHub Actions SP permission to use the run_as SP for pipeline deployments
# Required for DAB deployments that use run_as configuration
resource "databricks_access_control_rule_set" "run_as_sp_permissions" {
  name = "accounts/${var.databricks_account_id}/servicePrincipals/${data.databricks_service_principal.run_as_sp.application_id}/ruleSets/default"

  grant_rules {
    principals = [
      "servicePrincipals/${module.github_actions_service_principal.application_id}"
    ]
    role = "roles/servicePrincipal.user"
  }
}

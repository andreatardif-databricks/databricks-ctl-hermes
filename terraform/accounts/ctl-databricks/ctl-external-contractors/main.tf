# Trigger rebuild: 2026-02-11T00:00:00Z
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

  # Grant this SP permission to use the run_as SP for DAB deployments
  # This allows GitHub Actions to deploy Databricks Asset Bundles (DAB) as the run_as service principal
  # The run_as SP owns the deployed resources while this SP orchestrates the deployment
  run_as_service_principal_ids = [data.databricks_service_principal.run_as_sp.application_id]
}

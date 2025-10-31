# ==============================================================================
# CTL-DEV GITHUB ACTIONS SERVICE PRINCIPAL
# ==============================================================================
# Creates a Databricks Service Principal with OBO token for GitHub Actions
# in the ctl-dev workspace

module "github_actions_service_principal" {
  source = "../../../modules/databricks-service-principal"

  service_display_name       = var.service_display_name
  workspace_name             = var.workspace_id
  region                     = local.region
  add_to_pat_group           = true
  create_obo_token           = true
  obo_token_comment          = "GitHub Actions deployment token for ${var.workspace_id}"

}

# ==============================================================================
# CTL-DEV GITHUB ACTIONS SERVICE PRINCIPAL
# ==============================================================================
# Creates a Databricks Service Principal with OBO token for GitHub Actions
# in the ctl-dev workspace

module "github_actions_service_principal" {
  source = "../../../modules/databricks-service-principal"

  display_name               = local.name_prefix
  add_to_pat_group           = true
  create_obo_token           = true
  obo_token_comment          = "GitHub Actions deployment token for ${var.workspace_id}"
  obo_token_lifetime_seconds = 0 # No expiration
}

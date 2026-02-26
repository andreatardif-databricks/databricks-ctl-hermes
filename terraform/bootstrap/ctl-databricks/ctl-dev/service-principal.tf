# ==============================================================================
# CTL-DEV GITHUB ACTIONS SERVICE PRINCIPAL
# ==============================================================================
# Creates a Databricks Service Principal with OBO token for GitHub Actions
# in the ctl-dev workspace.
#
# AUTHENTICATION VS AUTHORIZATION (run_as):
# -----------------------------------------
# The OBO token generated here gives GitHub Actions the IDENTITY of this SP.
# However, to deploy DABs with "run_as: <another_sp>", this SP needs explicit
# permission (servicePrincipal.user role) ON that other SP.
#
# Example flow:
#   1. GitHub Actions authenticates using OBO token -> identity = github-actions SP
#   2. DAB deploy with "run_as: hermes" -> needs servicePrincipal.user
#   3. Without this permission: "Cannot bind the service principal provided in
#      'run_as' field... must have 'servicePrincipal.user' role"
#
# The run_as_service_principal_ids variable grants this permission automatically.

# Rename state key from old list-based key (UUID) to new stable map key.
moved {
  from = module.github_actions_service_principal.databricks_access_control_rule_set.run_as_sp_permissions["97658637-38e6-4dd8-a891-af56d1c3c91c"]
  to   = module.github_actions_service_principal.databricks_access_control_rule_set.run_as_sp_permissions["hermes"]
}

# Lookup the run_as service principal used in alchemy's databricks.yml
# NOTE: This SP was created outside of Terraform (manually or via UI).
# Consider importing it to Terraform for proper lifecycle management.
data "databricks_service_principal" "hermes" {
  display_name = "ctl-dev-us-east-1-hermes"
}

module "github_actions_service_principal" {
  source = "../../../modules/databricks/service-principal"

  service_display_name = var.service_display_name
  workspace_name       = var.workspace_name
  region               = var.region
  add_to_pat_group     = var.add_to_pat_group
  create_obo_token     = var.create_obo_token
  obo_token_comment    = var.obo_token_comment
  allow_cluster_create = false # DAB-only SP, no direct cluster access needed

  # Grant this github-actions SP permission to use each run_as SP for DAB
  # deployments. Map keys are stable names so state addresses don't shift.
  run_as_service_principal_ids = {
    hermes = data.databricks_service_principal.hermes.application_id
  }
}

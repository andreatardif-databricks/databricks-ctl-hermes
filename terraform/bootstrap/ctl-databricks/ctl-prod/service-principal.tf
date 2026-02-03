# ==============================================================================
# CTL-PROD GITHUB ACTIONS SERVICE PRINCIPAL
# ==============================================================================
# Creates a Databricks Service Principal with OBO token for GitHub Actions
# in the ctl-prod workspace.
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

# Lookup the run_as service principal used in alchemy's databricks.yml
# NOTE: This SP was created outside of Terraform (manually or via UI).
# Consider importing it to Terraform for proper lifecycle management.
# TODO: Create hermes SP first, then uncomment this to enable run_as permissions
# data "databricks_service_principal" "hermes" {
#   display_name = "ctl-prod-us-east-1-hermes"
# }

module "github_actions_service_principal" {
  source = "../../../modules/databricks/service-principal"

  service_display_name = var.service_display_name
  workspace_name       = var.workspace_name
  region               = var.region
  add_to_pat_group     = var.add_to_pat_group
  create_obo_token     = var.create_obo_token
  obo_token_comment    = var.obo_token_comment
  allow_cluster_create = false # DAB-only SP, no direct cluster access needed

  # Grant permission to use hermes SP for "run_as" in DAB deployments.
  # This creates an access control rule ON the hermes SP, granting
  # this github-actions SP the servicePrincipal.user role.
  # TODO: Uncomment once hermes SP exists
  # run_as_service_principal_ids = [
  #   data.databricks_service_principal.hermes.application_id
  # ]
}

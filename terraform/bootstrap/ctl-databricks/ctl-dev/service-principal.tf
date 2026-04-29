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

  # Add the parallel OAuth-M2M SP as an additional principal on each run_as
  # rule set so DAB deploys keep working when alchemy switches to OAuth
  # (DATA-2078). The OBO instance owns the rule set during the rollout
  # because PUT-style rule sets cannot be co-managed by two module instances.
  run_as_sp_additional_principals = [
    module.github_actions_service_principal_oauth.acl_principal_id,
  ]
}

# ==============================================================================
# OAUTH M2M SERVICE PRINCIPAL (DATA-2079)
# ==============================================================================
# Parallel SP using OAuth M2M client credentials, provisioned alongside the
# existing OBO SP for the dual-secret rollout. Alchemy switches to this SP in
# DATA-2078; the OBO SP is decommissioned in DATA-2081 after soak.
#
# Distinct identity: display name carries the "-oauth" suffix so the two SPs
# do not collide in Databricks. Final secret path:
#   ctl-dev-us-east-1/ctl-dev-us-east-1-github-actions/credentials-oauth

module "github_actions_service_principal_oauth" {
  source = "../../../modules/databricks/service-principal"

  service_display_name = "${var.service_display_name}-oauth"
  workspace_name       = var.workspace_name
  region               = var.region
  auth_method          = "oauth_m2m"
  add_to_pat_group     = false # OAuth M2M does not use PAT
  create_obo_token     = false # OAuth M2M does not use OBO
  allow_cluster_create = false # DAB-only SP, no direct cluster access needed

  # Have the module write the OAuth credentials JSON directly into Secrets
  # Manager so the client_secret never leaves the module boundary.
  workspace_host                  = local.databricks_host
  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = aws_secretsmanager_secret.databricks_credentials_oauth.arn

  # run_as grants are owned by the OBO instance during rollout (see comment
  # above). This instance is added as an additional principal there.
}

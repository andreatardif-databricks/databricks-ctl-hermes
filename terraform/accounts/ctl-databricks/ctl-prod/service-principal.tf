# ==============================================================================
# CTL-PROD DATABRICKS SERVICE PRINCIPALS
# ==============================================================================
#
# Creates service principals for the ctl-prod workspace:
#
# Run-as SPs (one per service):
#   - Used as the "run_as" identity in DAB (Databricks Asset Bundle) deployments
#   - Owns the deployed jobs/pipelines
#   - No OBO token (not used for authentication)
#
# GitHub Actions SP (ctl-prod-github-actions):
#   - Used by GitHub Actions to authenticate with Databricks
#   - Has OBO token stored in Secrets Manager
#   - Granted servicePrincipal.user role on each run-as SP
#     so it can deploy DABs with "run_as: <sp_name>"

locals {
  # Run-as SPs managed by this workspace (future additions are map entries only).
  # Each entry can carry per-SP config while retaining stable state keys.
  run_as_service_principals_to_create = {
    chimera = {
      service_display_name = "chimera"
      allow_cluster_create = true
    }
    salesforce = {
      service_display_name = "salesforce"
      allow_cluster_create = true
    }
    alchemer = {
      service_display_name = "alchemer"
      allow_cluster_create = true
    }
  }

  # Unified run-as SP application IDs.
  run_as_service_principal_application_ids = {
    for key, module_ref in module.run_as_service_principals : key => module_ref.application_id
  }
}

# ==============================================================================
# RUN-AS SERVICE PRINCIPALS
# ==============================================================================

module "run_as_service_principals" {
  for_each = local.run_as_service_principals_to_create

  source = "../../../modules/databricks/service-principal"

  # display_name = "ctl-prod-us-east-1-chimera"
  workspace_name       = var.workspace_name
  service_display_name = each.value.service_display_name
  region               = var.region

  add_to_pat_group      = false
  create_obo_token      = false
  allow_cluster_create  = each.value.allow_cluster_create
  databricks_account_id = var.databricks_account_id

  grant_current_user_user_role = false

  providers = {
    databricks = databricks
    aws        = aws
  }
}

# ==============================================================================
# GITHUB ACTIONS SERVICE PRINCIPAL
# ==============================================================================

module "github_actions_service_principal" {
  source = "../../../modules/databricks/service-principal"

  # display_name = "ctl-prod-us-east-1-github-actions"
  workspace_name       = replace(var.workspace_name, "-${var.region}", "")
  service_display_name = "${var.region}-github-actions"
  region               = var.region

  add_to_pat_group           = var.add_to_pat_group
  create_obo_token           = var.create_obo_token
  obo_token_comment          = var.obo_token_comment
  obo_token_lifetime_seconds = var.obo_token_lifetime_seconds
  allow_cluster_create       = true
  databricks_account_id      = var.databricks_account_id

  # Grant this SP permission to deploy DABs that run_as each service SP
  run_as_service_principal_ids = local.run_as_service_principal_application_ids

  # Add the parallel OAuth-M2M SP as an additional principal on each run_as
  # rule set so DAB deploys keep working when alchemy switches to OAuth
  # (DATA-2078). The OBO instance owns the rule set during the rollout
  # because PUT-style rule sets cannot be co-managed by two module instances.
  run_as_sp_additional_principals = [
    module.github_actions_service_principal_oauth.acl_principal_id,
  ]

  providers = {
    databricks = databricks
    aws        = aws
  }

  depends_on = [module.run_as_service_principals]
}

# ==============================================================================
# OAUTH M2M SERVICE PRINCIPAL (DATA-2079)
# ==============================================================================
# Parallel SP using OAuth M2M client credentials, provisioned alongside the
# existing OBO SP for the dual-secret rollout. Provisioned in B1 (this ticket)
# even though prod cutover is B2 (DATA-2072) because alchemy is shared code:
# the moment alchemy flips to OAuth-only in DATA-2078, every env's workflows
# need OAuth creds available. The prod OBO SP decommission stays in B2/DATA-2072.
#
# Distinct identity: display name carries the "-oauth" suffix so the two SPs
# do not collide in Databricks. Final secret path:
#   ctl-prod-us-east-1/ctl-prod-us-east-1-github-actions/credentials-oauth

module "github_actions_service_principal_oauth" {
  source = "../../../modules/databricks/service-principal"

  # display_name = "ctl-prod-us-east-1-github-actions-oauth"
  workspace_name       = replace(var.workspace_name, "-${var.region}", "")
  service_display_name = "${var.region}-github-actions-oauth"
  region               = var.region

  auth_method           = "oauth_m2m"
  add_to_pat_group      = false # OAuth M2M does not use PAT
  create_obo_token      = false # OAuth M2M does not use OBO
  allow_cluster_create  = true
  databricks_account_id = var.databricks_account_id

  # Have the module write the OAuth credentials JSON directly into Secrets
  # Manager so the client_secret never leaves the module boundary.
  workspace_host                  = "https://${var.databricks_host}"
  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = aws_secretsmanager_secret.databricks_credentials_oauth.arn

  # run_as grants are owned by the OBO instance during rollout (see comment
  # above). This instance is added as an additional principal there.

  providers = {
    databricks = databricks
    aws        = aws
  }

  depends_on = [module.run_as_service_principals]
}

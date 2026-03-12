# ==============================================================================
# CTL-STAGE DATABRICKS SERVICE PRINCIPALS
# ==============================================================================
#
# Creates service principals for the ctl-stage workspace:
#
# Run-as SPs (one per service):
#   - Used as the "run_as" identity in DAB (Databricks Asset Bundle) deployments
#   - Owns the deployed jobs/pipelines
#   - No OBO token (not used for authentication)
#
# GitHub Actions SP (ctl-stage-github-actions):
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
# CHIMERA RUN-AS SERVICE PRINCIPAL
# ==============================================================================

module "run_as_service_principals" {
  for_each = local.run_as_service_principals_to_create

  source = "../../../modules/databricks/service-principal"

  # display_name = "ctl-stage-us-east-1-chimera"
  workspace_name       = var.workspace_name
  service_display_name = each.value.service_display_name
  region               = var.aws_region

  add_to_pat_group      = false
  create_obo_token      = false
  allow_cluster_create  = each.value.allow_cluster_create
  databricks_account_id = var.databricks_account_id

  grant_current_user_user_role = false

  providers = {
    databricks = databricks.workspace
    aws        = aws
  }
}

# ==============================================================================
# GITHUB ACTIONS SERVICE PRINCIPAL
# ==============================================================================

module "github_actions_service_principal" {
  source = "../../../modules/databricks/service-principal"

  # display_name = "ctl-stage-us-east-1-github-actions"
  workspace_name       = replace(var.workspace_name, "-${var.aws_region}", "")
  service_display_name = "${var.aws_region}-github-actions"
  region               = var.aws_region

  add_to_pat_group           = var.add_to_pat_group
  create_obo_token           = var.create_obo_token
  obo_token_comment          = var.obo_token_comment
  obo_token_lifetime_seconds = var.obo_token_lifetime_seconds
  allow_cluster_create       = true
  databricks_account_id      = var.databricks_account_id

  # Grant this SP permission to deploy DABs that run_as each service SP
  run_as_service_principal_ids = local.run_as_service_principal_application_ids

  providers = {
    databricks = databricks.workspace
    aws        = aws
  }

  depends_on = [module.run_as_service_principals]
}

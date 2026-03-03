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
# Note: The GitHub Actions SP (ctl-stage-github-actions) is defined in
# terraform/bootstrap/us-staging/service-principal.tf

# ==============================================================================
# CHIMERA RUN-AS SERVICE PRINCIPAL
# ==============================================================================

module "chimera_service_principal" {
  source = "../../../modules/databricks/service-principal"

  # display_name = "ctl-stage-us-east-1-chimera"
  workspace_name       = var.workspace_name
  service_display_name = "chimera"
  region               = var.aws_region

  add_to_pat_group      = false
  create_obo_token      = false
  allow_cluster_create  = false
  databricks_account_id = var.databricks_account_id

  grant_current_user_user_role = false

  providers = {
    databricks = databricks.workspace
    aws        = aws
  }
}

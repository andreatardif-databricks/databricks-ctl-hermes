# ==============================================================================
# GITHUB ACTIONS DATABRICKS CREDENTIALS SECRET
# ==============================================================================
# Stores the GitHub Actions SP OBO token in AWS Secrets Manager so that
# GitHub Actions workflows can authenticate with the ctl-stage Databricks workspace.
#
# Secret path: ctl-stage-us-east-1/ctl-stage-us-east-1-github-actions/credentials
# Read by: GitHub Actions via OIDC role in us-staging account

module "databricks_credentials_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "${var.workspace_name}-${var.aws_region}/${var.workspace_name}-${var.aws_region}-github-actions/credentials"
  secret_description = "Databricks credentials for GitHub Actions in ${var.workspace_name}-${var.aws_region}"

  secret_value = jsonencode({
    host                 = local.workspace_host
    token                = module.github_actions_service_principal.obo_token
    service_principal_id = module.github_actions_service_principal.service_principal_id
    application_id       = module.github_actions_service_principal.application_id
    display_name         = module.github_actions_service_principal.display_name
  })

  recovery_window_days  = 30
  ignore_secret_changes = false

  purpose_tag = "github-actions-databricks-credentials"
  common_tags = var.common_tags

  depends_on = [module.github_actions_service_principal]
}

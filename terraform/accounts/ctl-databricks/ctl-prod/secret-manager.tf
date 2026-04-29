# ==============================================================================
# GITHUB ACTIONS DATABRICKS CREDENTIALS SECRET
# ==============================================================================
# Stores the GitHub Actions SP OBO token in AWS Secrets Manager so that
# GitHub Actions workflows can authenticate with the ctl-prod Databricks workspace.
#
# Secret path: ctl-prod-us-east-1/ctl-prod-us-east-1-github-actions/credentials
# Read by: GitHub Actions via OIDC role in ctl-databricks account

module "databricks_credentials_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "${var.workspace_name}/${var.workspace_name}-github-actions/credentials"
  secret_description = "Databricks credentials for GitHub Actions in ${var.workspace_name}"

  secret_value = jsonencode({
    host                 = "https://${var.databricks_host}"
    token                = module.github_actions_service_principal.obo_token
    service_principal_id = module.github_actions_service_principal.service_principal_id
    application_id       = module.github_actions_service_principal.application_id
  })

  recovery_window_days  = 30
  ignore_secret_changes = false

  purpose_tag = "github-actions-databricks-credentials"
  common_tags = var.common_tags

  depends_on = [module.github_actions_service_principal]
}

# ==============================================================================
# OAUTH M2M CREDENTIALS SECRET (DATA-2079)
# ==============================================================================
# Parallel secret holding OAuth M2M client credentials for the new SP. Lives
# alongside the OBO secret during the rollout; the OBO secret is removed in
# B2/DATA-2072 after soak. Alchemy reads this secret in DATA-2078.
#
# Only the secret SHELL is created here. The SP module writes the version
# (JSON: {workspace_host, application_id, client_id, client_secret}) directly
# via store_token_in_secrets_manager so the client_secret never has to leave
# the module boundary as a Terraform output.
#
# Secret path: ctl-prod-us-east-1/ctl-prod-us-east-1-github-actions/credentials-oauth

resource "aws_secretsmanager_secret" "databricks_credentials_oauth" {
  name                    = "${var.workspace_name}/${var.workspace_name}-github-actions/credentials-oauth"
  description             = "Databricks OAuth M2M credentials for GitHub Actions in ${var.workspace_name}"
  recovery_window_in_days = 30

  tags = merge(var.common_tags, {
    Name    = "${var.workspace_name}/${var.workspace_name}-github-actions/credentials-oauth"
    Purpose = "github-actions-databricks-credentials-oauth"
  })
}

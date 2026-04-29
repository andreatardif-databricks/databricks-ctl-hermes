# ==============================================================================
# AWS SECRETS MANAGER FOR DATABRICKS CREDENTIALS
# ==============================================================================
# Stores Databricks Service Principal credentials in AWS Secrets Manager

module "databricks_credentials_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "${local.workspace_name}-${local.region}/${local.name_prefix}/credentials"
  secret_description = "Databricks credentials for GitHub Actions in ${local.workspace_name}"

  secret_value = jsonencode({
    host                 = local.databricks_host
    token                = module.github_actions_service_principal.obo_token
    service_principal_id = module.github_actions_service_principal.service_principal_id
    application_id       = module.github_actions_service_principal.application_id
    display_name         = module.github_actions_service_principal.display_name
  })

  recovery_window_days = 30

  # Allow Terraform to update the secret when token is rotated
  ignore_secret_changes = false

  purpose_tag = "github-actions-databricks-credentials"
  common_tags = local.common_tags
  depends_on  = [module.github_actions_service_principal]
}

# ==============================================================================
# OAUTH M2M CREDENTIALS SECRET (DATA-2079)
# ==============================================================================
# Parallel secret holding OAuth M2M client credentials for the new SP. Lives
# alongside the OBO secret during the rollout; the OBO secret is removed in
# DATA-2081 after soak. Alchemy reads this secret in DATA-2078.
#
# Only the secret SHELL is created here. The SP module writes the version
# (JSON: {workspace_host, application_id, client_id, client_secret}) directly
# via store_token_in_secrets_manager so the client_secret never has to leave
# the module boundary as a Terraform output.

resource "aws_secretsmanager_secret" "databricks_credentials_oauth" {
  name                    = "${local.workspace_name}-${local.region}/${local.name_prefix}/credentials-oauth"
  description             = "Databricks OAuth M2M credentials for GitHub Actions in ${local.workspace_name}"
  recovery_window_in_days = 30

  tags = merge(local.common_tags, {
    Name    = "${local.workspace_name}-${local.region}/${local.name_prefix}/credentials-oauth"
    Purpose = "github-actions-databricks-credentials-oauth"
  })
}

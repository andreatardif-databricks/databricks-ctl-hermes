# ==============================================================================
# AWS SECRETS MANAGER FOR DATABRICKS CREDENTIALS
# ==============================================================================
# Stores Databricks Service Principal credentials in AWS Secrets Manager

module "databricks_credentials_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "${local.workspace_id}-${local.region}/${local.name_prefix}/credentials"
  secret_description = "Databricks credentials for GitHub Actions in ${var.workspace_id}"
  
  secret_value = jsonencode({
    host                    = local.databricks_host
    token                   = module.github_actions_service_principal.obo_token
    service_principal_id    = module.github_actions_service_principal.service_principal_id
    application_id          = module.github_actions_service_principal.application_id
    display_name            = module.github_actions_service_principal.display_name
  })

  # Use AWS managed key for simplicity
  create_kms_key       = false
  recovery_window_days = 30
  
  # Allow Terraform to update the secret when token is rotated
  ignore_secret_changes = false

  purpose_tag = "github-actions-databricks-credentials"
  common_tags = local.common_tags
}

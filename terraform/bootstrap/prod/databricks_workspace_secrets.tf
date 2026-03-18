# ==============================================================================
# DATABRICKS WORKSPACE CREDENTIALS FOR CONVOSIM LAMBDA
# ==============================================================================
# Bootstrap secrets for Databricks workspace authentication.
# These credentials are used by the convosim Lambda terraform to create
# service principals in ctl-prod workspace.
#
# Secrets are manually populated, terraform only creates manages the resource

module "ctl_prod_workspace_token" {
  source = "../../modules/aws-secret-manager"

  secret_name           = "databricks/workspace-tf-tokens/ctl-prod-us-east-1"
  secret_description    = "Databricks workspace credentials for ctl-prod (host + token)"
  secret_value          = jsonencode({ workspace_host = "PLACEHOLDER", workspace_token = "PLACEHOLDER" })
  ignore_secret_changes = true
  purpose_tag           = "databricks-workspace-auth"
  common_tags           = local.common_tags
}

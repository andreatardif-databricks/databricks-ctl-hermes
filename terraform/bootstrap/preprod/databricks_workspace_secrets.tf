# ==============================================================================
# DATABRICKS WORKSPACE CREDENTIALS FOR CONVOSIM LAMBDA
# ==============================================================================
# Bootstrap secrets for Databricks workspace authentication.
# These credentials are used by the convosim Lambda terraform to create
# service principals in ctl-dev and ctl-datascience workspaces.
#
# After terraform apply, populate secrets manually with actual credentials:
#   aws secretsmanager put-secret-value \
#     --secret-id "databricks/workspace-tf-tokens/ctl-dev-us-east-1" \
#     --secret-string '{"workspace_host":"https://...","workspace_token":"dapi..."}'

module "ctl_dev_workspace_token" {
  source = "../../modules/aws-secret-manager"

  secret_name           = "databricks/workspace-tf-tokens/ctl-dev-us-east-1"
  secret_description    = "Databricks workspace credentials for ctl-dev (host + token)"
  secret_value          = jsonencode({ workspace_host = "PLACEHOLDER", workspace_token = "PLACEHOLDER" })
  ignore_secret_changes = true
  purpose_tag           = "databricks-workspace-auth"
  common_tags           = local.common_tags
}

module "ctl_datascience_workspace_token" {
  source = "../../modules/aws-secret-manager"

  secret_name           = "databricks/workspace-tf-tokens/ctl-datascience-us-east-1"
  secret_description    = "Databricks workspace credentials for ctl-datascience (host + token)"
  secret_value          = jsonencode({ workspace_host = "PLACEHOLDER", workspace_token = "PLACEHOLDER" })
  ignore_secret_changes = true
  purpose_tag           = "databricks-workspace-auth"
  common_tags           = local.common_tags
}

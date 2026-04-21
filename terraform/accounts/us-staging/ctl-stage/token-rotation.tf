# terraform/accounts/us-staging/ctl-stage/token-rotation.tf
# Standalone workspace automation token with automated 30-day rotation.
#
# Decoupled from the workspace resource so the token can be rotated without
# recreating the workspace. On each terraform apply after the 30-day window,
# the module's time_rotating resource is refreshed, which triggers replacement
# of the Databricks token, which updates Secrets Manager.
#
# To rotate immediately: terraform taint module.workspace_token.time_rotating.this

module "workspace_token" {
  source = "../../../modules/databricks/workspace-token"

  providers = {
    databricks = databricks.workspace
  }

  comment       = "Terraform workspace automation token"
  rotation_days = 30
  lifetime_days = 35
  workspace_url = databricks_mws_workspaces.this.workspace_url
}

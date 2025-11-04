# Local variables
locals {
  account_id    = data.aws_caller_identity.current.account_id
  region        = data.aws_region.current.name
  workspace_name = var.workspace_name
  
  name_prefix = "${var.workspace_name}-${local.region}-github-actions"

  common_tags = merge(var.common_tags, {
    Environment = var.workspace_name
    Workspace   = var.workspace_name
    ManagedBy   = "terraform"
    Module      = "github-actions-service-principal"
    Purpose     = "github-actions-deployment"
  })

  databricks_host  = jsondecode(data.aws_secretsmanager_secret_version.databricks_config.secret_string).workspace_host
  databricks_token = jsondecode(data.aws_secretsmanager_secret_version.databricks_config.secret_string).workspace_token
}

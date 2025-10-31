# Local variables
locals {
  account_id   = data.aws_caller_identity.current.account_id
  region       = data.aws_region.current.name
  workspace_id = var.workspace_id
  
  name_prefix = "${var.workspace_id}-${local.region}-github-actions"

  common_tags = merge(var.common_tags, {
    Environment = var.workspace_id
    Workspace   = var.workspace_id
    ManagedBy   = "terraform"
    Module      = "github-actions-service-principal"
    Purpose     = "github-actions-deployment"
  })

  databricks_host  = jsondecode(data.aws_secretsmanager_secret_version.databricks_config.secret_string).workspace_host
  databricks_token = jsondecode(data.aws_secretsmanager_secret_version.databricks_config.secret_string).workspace_token
}

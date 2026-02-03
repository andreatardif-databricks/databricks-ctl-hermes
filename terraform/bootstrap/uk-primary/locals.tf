locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name

  # UK doesn't have its own Databricks workspace - data goes to the central US workspaces
  # If UK-specific Databricks is added later, add environments here like: ["uk-dev", "uk-prod"]
  databricks_environments = []

  # Generate Secret ARNs for Databricks environments (empty for now)
  databricks_secret_arns = [
    for env in local.databricks_environments :
    "arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:${env}-${local.region}/*"
  ]

  common_tags = merge(var.common_tags, {
    Environment = var.environment
    Project     = var.project_name
    ManagedBy   = "terraform"
    Module      = "bootstrap"
  })
}

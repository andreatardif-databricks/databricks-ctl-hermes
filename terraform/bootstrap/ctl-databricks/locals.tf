locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name

  # Databricks workspace environments that GitHub Actions can access
  databricks_environments = ["ctl-dev", "ctl-stage", "ctl-prod", "ctl-external-contractors"]

  # Generate Secret ARNs for all Databricks environments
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

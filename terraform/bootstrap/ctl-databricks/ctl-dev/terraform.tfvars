# ==============================================================================
# TERRAFORM CONFIGURATION FILE FOR CTL-DEV
# ==============================================================================
# Variable values for the ctl-dev Databricks workspace GitHub Actions setup

# Project Configuration
project_name = "hermes"
workspace_id = "ctl-dev"

# Databricks Configuration
# Credentials are automatically read from AWS Secrets Manager
# Secret name: databricks/workspace-tf-tokens/ctl-dev-us-east-1
# Expected format:
# {
#   "workspace_host": "https://dbc-xxxxx.cloud.databricks.com",
#   "workspace_token": "dapi..."
# }
#
# To create the secret:
# aws secretsmanager create-secret \
#   --name databricks/workspace-tf-tokens/ctl-dev-us-east-1 \
#   --secret-string '{"workspace_host":"https://dbc-xxx.cloud.databricks.com","workspace_token":"dapi..."}'

# Common Tags
common_tags = {
  Project     = "hermes"
  Environment = "ctl-dev"
  ManagedBy   = "terraform"
  Team        = "data-engineering"
  Purpose     = "github-actions-cicd"
}

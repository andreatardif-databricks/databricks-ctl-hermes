# ==============================================================================
# TERRAFORM CONFIGURATION FILE FOR CTL-DEV
# ==============================================================================
# Variable values for the ctl-dev Databricks workspace GitHub Actions setup

# Project Configuration
workspace_id = "ctl-dev"

# Common Tags
common_tags = {
  Project     = "hermes"
  Environment = "ctl-dev"
  ManagedBy   = "terraform"
  Team        = "data-engineering"
  Purpose     = "github-actions-cicd"
}

# ==============================================================================
# TERRAFORM CONFIGURATION FILE FOR CTL-PROD
# ==============================================================================

# Project Configuration
workspace_name = "ctl-prod"
region         = "us-east-1"

# Common Tags
common_tags = {
  Project     = "hermes"
  Environment = "ctl-prod"
  ManagedBy   = "terraform"
  Purpose     = "github-actions-deployment"
}

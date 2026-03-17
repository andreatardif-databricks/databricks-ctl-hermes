provider "aws" {
  # Only use profile for local development; CI uses OIDC env credentials
  profile = var.aws_profile != "" ? var.aws_profile : null
  region  = var.aws_region
}

# Data sources for current AWS context
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

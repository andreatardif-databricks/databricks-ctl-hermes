# ==============================================================================
# PROVIDER CONFIGURATION
# ==============================================================================
# Configures the AWS provider for the uk-primary account (115258851062)
# Uses eu-west-2 region for UK-based infrastructure

provider "aws" {
  region = var.aws_region

  # Apply common tags to all resources automatically
  default_tags {
    tags = var.common_tags
  }
}

# ==============================================================================
# PROVIDER CONFIGURATION
# ==============================================================================
# Configures the AWS provider for the ca-primary account (347084598518)
# Uses ca-central-1 region where the Platform database resides

provider "aws" {
  region = var.aws_region

  # Apply common tags to all resources automatically
  default_tags {
    tags = var.common_tags
  }
}

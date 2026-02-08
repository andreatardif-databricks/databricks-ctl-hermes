provider "aws" {
  region = var.aws_region
  # Only use profile for local development; CI uses OIDC env credentials
  profile = var.aws_profile != "" ? var.aws_profile : null

  default_tags {
    tags = local.common_tags
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

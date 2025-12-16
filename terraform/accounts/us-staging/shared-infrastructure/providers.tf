# terraform/accounts/us-staging/shared-infrastructure/providers.tf
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = var.common_tags
  }
}

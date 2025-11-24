# terraform/accounts/ctl-databricks/research-impact-backup/providers.tf

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = var.common_tags
  }
}

# terraform/accounts/innovation-sandbox/shared-infrastructure/providers.tf

terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  # Role assumption is handled by Spacelift AWS integration
  # The Spacelift AWS integration attachment already assumes the deployment role
  # Adding assume_role here would cause a circular role assumption error

  default_tags {
    tags = var.common_tags
  }
}

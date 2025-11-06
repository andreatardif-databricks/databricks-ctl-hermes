# terraform/accounts/ctl-databricks/shared-infrastructure/providers.tf

terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
  
  # Assume role for ctl-databricks account deployment
  assume_role {
    role_arn = "arn:aws:iam::135624721198:role/hermes-ctl-databricks-spacelift-deploy"
  }

  default_tags {
    tags = var.common_tags
  }
}

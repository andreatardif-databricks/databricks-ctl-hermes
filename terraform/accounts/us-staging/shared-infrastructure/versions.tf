# terraform/accounts/us-staging/shared-infrastructure/versions.tf
terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket = "hermes-us-staging-terraform-state"
    key    = "accounts/us-staging/shared-infrastructure/terraform.tfstate"
    region = "us-east-1"
  }
}

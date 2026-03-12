terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket  = "hermes-shared-infra-terraform-state"
    key     = "bootstrap/innovation-sandbox/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}

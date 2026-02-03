terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Use local backend for initial bootstrap. Once the GHA role exists and
  # shared-infra bucket policy is updated, migrate to S3 backend:
  #
  # backend "s3" {
  #   bucket  = "hermes-shared-infra-terraform-state"
  #   key     = "bootstrap/uk-primary/terraform.tfstate"
  #   region  = "us-east-1"
  #   encrypt = true
  # }
}

# terraform/accounts/us-staging/shared-infrastructure/backend.tf

terraform {
  backend "s3" {
    bucket  = "hermes-us-staging-terraform-state"
    key     = "accounts/us-staging/shared-infrastructure/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}

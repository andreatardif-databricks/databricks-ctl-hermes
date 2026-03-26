# terraform/accounts/us-staging/shared-infrastructure/backend.tf

terraform {
  backend "s3" {
    bucket  = "hermes-innovation-sandbox-us-east-1-terraform-state"
    key     = "accounts/innovation-sandbox/shared-infrastructure/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}

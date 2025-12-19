# terraform/accounts/us-staging/ctl-stage/backend.tf

terraform {
  backend "s3" {
    bucket  = "hermes-us-staging-terraform-state"
    key     = "accounts/us-staging/ctl-stage/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}

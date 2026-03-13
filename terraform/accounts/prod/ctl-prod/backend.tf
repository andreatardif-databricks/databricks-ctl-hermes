terraform {
  backend "s3" {
    bucket       = "hermes-prod-us-east-1-terraform-state"
    key          = "accounts/prod/ctl-prod/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

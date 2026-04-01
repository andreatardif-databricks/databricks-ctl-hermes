terraform {
  backend "s3" {
    bucket  = "hermes-prod-us-east-1-terraform-state"
    key     = "accounts/prod/shared-infrastructure/monitoring/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true

    # S3-native state locking (requires Terraform 1.9+ or OpenTofu 1.8+)
    use_lockfile = true
  }
}

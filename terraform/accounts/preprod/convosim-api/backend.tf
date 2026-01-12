terraform {
  backend "s3" {
    bucket       = "hermes-preprod-terraform-state"
    key          = "accounts/preprod/convosim-api/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true

    # S3-native state locking (requires Terraform 1.9+ or OpenTofu 1.8+)
    use_lockfile = true
  }
}

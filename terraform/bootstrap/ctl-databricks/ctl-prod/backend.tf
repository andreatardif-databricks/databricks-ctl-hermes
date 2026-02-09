# Backend configuration for bootstrap state
# Uses S3 bucket created by parent bootstrap configuration
terraform {
  backend "s3" {
    bucket  = "hermes-ctl-databricks-terraform-state"
    key     = "bootstrap/ctl-databricks/ctl-prod/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true

    # S3-native state locking (requires Terraform 1.9+ or OpenTofu 1.8+)
    use_lockfile = true
  }
}

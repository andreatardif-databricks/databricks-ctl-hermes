# Backend configuration for Terraform state
# State is stored in S3 with S3-native locking (no DynamoDB needed)
# Spacelift uses the deployment role, local users use their SSO credentials
terraform {
  backend "s3" {
    bucket  = "hermes-ctl-databricks-terraform-state"
    key     = "accounts/ctl-databricks/ctl-datascience/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true

    # S3-native state locking (requires Terraform 1.9+ or OpenTofu 1.8+)
    use_lockfile = true
  }
}

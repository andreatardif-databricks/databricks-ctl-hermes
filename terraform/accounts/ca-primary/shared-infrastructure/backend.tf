# ==============================================================================
# TERRAFORM BACKEND CONFIGURATION
# ==============================================================================
# Backend configuration for Terraform state storage in S3
# State is stored in S3 with S3-native locking (no DynamoDB needed)
# Spacelift uses the deployment role, local users use their SSO credentials

terraform {
  backend "s3" {
    bucket  = "hermes-ca-primary-terraform-state"
    key     = "accounts/ca-primary/terraform.tfstate"
    region  = "ca-central-1"
    encrypt = true

    # S3-native state locking (requires Terraform 1.9+ or OpenTofu 1.8+)
    use_lockfile = true
  }
}

# NOTE:
# - Spacelift will assume the deployment role via its AWS integration
# - Local users will use their SSO credentials (read-only recommended)
# - Only Spacelift should run 'tofu apply' (controlled via IAM permissions)

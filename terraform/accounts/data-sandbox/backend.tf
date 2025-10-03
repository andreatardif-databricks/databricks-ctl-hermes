# Backend configuration for Terraform state
# State is stored in S3 with S3-native locking (no DynamoDB needed)
# Spacelift has write access, local users should have read-only access
terraform {
  backend "s3" {
    bucket  = "hermes-data-sandbox-terraform-state"
    key     = "data-sandbox/terraform.spacelift.tfstate"
    region  = "us-east-1"
    encrypt = true

    # S3-native state locking (requires Terraform 1.9+ or OpenTofu 1.8+)
    use_lockfile = true

    # Use the deployment role
    role_arn = "arn:aws:iam::851725615284:role/hermes-data-sandbox-spacelift-deploy"
  }
}
# NOTE: Spacelift will use this same backend configuration
# Local users can run 'tofu plan' to see changes
# Only Spacelift should run 'tofu apply' (controlled via IAM permissions)

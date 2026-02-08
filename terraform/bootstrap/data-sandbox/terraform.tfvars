# terraform/bootstrap/data-sandbox/terraform.tfvars

# AWS Configuration
# aws_profile is intentionally not set here - CI uses OIDC credentials.
# For local development, use: TF_VAR_aws_profile=data-sandbox-sso-administrator-access
aws_region = "us-east-1"

# Project Configuration
project_name = "hermes"
environment  = "data-sandbox"

# S3 Configuration
# s3_bucket_name = null  # Will auto-generate: hermes-data-sandbox-terraform-state
enable_s3_versioning = false
s3_force_destroy     = false # Set to true only if you want to allow bucket deletion with objects

# S3 Lifecycle Management
s3_lifecycle_rules = [
  {
    id                                     = "cleanup_old_state_versions"
    enabled                                = true
    noncurrent_version_expiration_days     = 90 # Delete old state versions after 90 days
    abort_incomplete_multipart_upload_days = 7  # Clean up failed uploads after 7 days
  }
]

# Security
enable_kms_encryption = false # Use AES256 for simplicity, set to true for enhanced security

# GitHub Actions Configuration
create_github_oidc_provider = true
# Note: github_repos defaults to ["hermes"] in variables.tf
use_admin_policy = false # Use custom policy for better security

# External Data Plane Access Configuration
# Using direct trust relationship without external ID

# Common Tags
common_tags = {
  Owner      = "data-eng-team"
  Purpose    = "terraform-backend"
  CostCenter = "engineering"
  Backup     = "required"
}

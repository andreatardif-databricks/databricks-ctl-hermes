# terraform/bootstrap/prod/terraform.tfvars

# AWS Configuration
# aws_profile is intentionally not set here - CI uses OIDC credentials.
# For local development, use: TF_VAR_aws_profile=prod-sso-administrator-access
aws_region = "us-east-1"

# Project Configuration
project_name = "hermes"
environment  = "prod"

# S3 Configuration
# s3_bucket_name = null  # Will auto-generate: hermes-prod-terraform-state
enable_s3_versioning = true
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

# IAM Configuration
use_admin_policy = false # Use custom policy for better security

# GitHub Actions Configuration
github_repos         = ["hermes", "forge"] # forge hosts application code and GHA CI/CD workflows
create_oidc_provider = false               # GitHub OIDC provider already exists in prod (created by another service)

# Common Tags
common_tags = {
  Owner      = "data-eng-team"
  Purpose    = "spacelift-bootstrap"
  CostCenter = "engineering"
}

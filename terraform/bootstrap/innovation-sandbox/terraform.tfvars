# terraform/bootstrap/innovation-sandbox/terraform.tfvars

# AWS Configuration
# aws_profile is intentionally not set here - CI uses OIDC credentials.
# For local development, use: TF_VAR_aws_profile=innovation-sandbox
aws_region = "us-east-1"

# Project Configuration
project_name = "hermes"
environment  = "innovation-sandbox"

# S3 Configuration
# s3_bucket_name = null  # Will auto-generate: hermes-innovation-sandbox-us-east-1-terraform-state
enable_s3_versioning = true
s3_force_destroy     = false

# S3 Lifecycle Management
s3_lifecycle_rules = [
  {
    id                                     = "cleanup_old_state_versions"
    enabled                                = true
    noncurrent_version_expiration_days     = 90
    abort_incomplete_multipart_upload_days = 7
  }
]

# Security
enable_kms_encryption = false # Use AES256 for simplicity

# IAM Configuration
use_admin_policy = false # Use custom policy for better security

# GitHub Actions Configuration
github_repos         = ["hermes", "dev-intel"]
create_oidc_provider = false # GitHub OIDC provider already exists in innovation-sandbox

# Common Tags
common_tags = {
  Owner      = "data-eng-team"
  Purpose    = "spacelift-bootstrap"
  CostCenter = "engineering"
}

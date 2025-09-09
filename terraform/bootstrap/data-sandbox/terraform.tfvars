# terraform/bootstrap/data-sandbox/terraform.tfvars

# AWS Configuration
aws_profile = "data-sandbox"
aws_region  = "us-east-1"

# Project Configuration
project_name = "hermes"
environment  = "data-sandbox"

# S3 Configuration
# s3_bucket_name = null  # Will auto-generate: hermes-data-sandbox-terraform-state
enable_s3_versioning = false
s3_force_destroy     = false  # Set to true only if you want to allow bucket deletion with objects

# S3 Lifecycle Management
s3_lifecycle_rules = [
  {
    id                                     = "cleanup_old_state_versions"
    enabled                               = true
    noncurrent_version_expiration_days    = 90  # Delete old state versions after 90 days
    abort_incomplete_multipart_upload_days = 7   # Clean up failed uploads after 7 days
  }
]

# DynamoDB Configuration  
# dynamodb_table_name = null  # Will auto-generate: hermes-data-sandbox-terraform-locks
dynamodb_billing_mode           = "PAY_PER_REQUEST"  # Cost-effective for low usage
enable_point_in_time_recovery   = false             # Enable for production environments

# Security
enable_kms_encryption = false  # Use AES256 for simplicity, set to true for enhanced security

# GitHub Actions Configuration
create_github_oidc_provider = false
github_repo                 = "CrisisTextLine/hermes"
use_admin_policy           = false  # Use custom policy for better security

# Common Tags
common_tags = {
  Owner       = "data-eng-team"
  Purpose     = "terraform-backend"
  CostCenter  = "engineering"
  Backup      = "required"
}
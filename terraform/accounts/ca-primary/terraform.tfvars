# ==============================================================================
# TERRAFORM VARIABLES - ca-primary Account
# ==============================================================================
# This file contains the actual values for the KHP Webchat Export infrastructure
# Values marked as TBD must be confirmed with the INFRA team or KHP

# ------------------------------------------------------------------------------
# Project & Environment (No changes needed)
# ------------------------------------------------------------------------------

project_name   = "hermes"
environment    = "ca-primary"
aws_region     = "ca-central-1"
aws_account_id = "347084598518"

# ------------------------------------------------------------------------------
# Common Tags (No changes needed)
# ------------------------------------------------------------------------------

common_tags = {
  Project     = "hermes"
  Environment = "ca-primary"
  ManagedBy   = "terraform"
  Repository  = "CrisisTextLine/hermes"
  Purpose     = "khp-webchat-export"
}

# ------------------------------------------------------------------------------
# VPC Configuration
# ------------------------------------------------------------------------------
# ⚠️ ACTION REQUIRED: Confirm these values with INFRA team
# The Lambda needs to run in a VPC that has access to the Platform RDS instance

# VPC ID where Platform RDS is accessible
vpc_id = "vpc-XXXXXXXX" # TBD - Confirm with INFRA

# Private subnet IDs for Lambda execution (must have RDS access)
subnet_ids = [
  "subnet-XXXXXXXX", # TBD - Confirm with INFRA
  "subnet-YYYYYYYY", # TBD - Confirm with INFRA
]

# Security group ID that allows access to Platform RDS
rds_security_group_id = "sg-XXXXXXXX" # TBD - Confirm with INFRA

# ------------------------------------------------------------------------------
# Secrets Manager ARNs
# ------------------------------------------------------------------------------
# ⚠️ ACTION REQUIRED: Confirm these secret ARNs with INFRA team
# These secrets must exist in ca-primary (347084598518) account

# ARN of the Secrets Manager secret containing AES-256 encryption key
# Used to decrypt IP addresses from the database
encryption_key_secret_arn = "arn:aws:secretsmanager:ca-central-1:347084598518:secret:platform/encryption-key-XXXXX" # TBD - Confirm with INFRA

# ARN of the Secrets Manager secret containing MySQL database credentials
# Must include host, username, password, and database name
db_credentials_secret_arn = "arn:aws:secretsmanager:ca-central-1:347084598518:secret:platform/db-credentials-XXXXX" # TBD - Confirm with INFRA

# ------------------------------------------------------------------------------
# KHP S3 Cross-Account Configuration
# ------------------------------------------------------------------------------
# ⚠️ ACTION REQUIRED: Get these values from KHP
# KHP must provide their AWS account ID and S3 bucket details

# KHP AWS account ID
khp_aws_account_id = "TBD" # Pending from KHP

# KHP S3 bucket name where CSV will be delivered
khp_s3_bucket_name = "TBD" # Pending from KHP

# S3 key prefix for CSV files (e.g., "ctl-exports/")
khp_s3_prefix = "ctl-exports/" # Confirm with KHP

# ------------------------------------------------------------------------------
# Lambda Configuration (Defaults - can be adjusted if needed)
# ------------------------------------------------------------------------------

# Lambda timeout in seconds (5 minutes should be sufficient)
lambda_timeout = 300

# Lambda memory size in MB (512MB sufficient for CSV export)
lambda_memory_size = 512

# CloudWatch log retention period in days
log_retention_days = 30

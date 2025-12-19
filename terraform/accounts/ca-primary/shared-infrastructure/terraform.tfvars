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
# Data VPC where the ctl-data-prod RDS instance is located

# VPC ID - data_vpc for direct RDS access without cross-VPC peering
vpc_id = "vpc-48e3de21" # data_vpc

# Private subnet IDs for Lambda execution (database subnets in data_vpc)
subnet_ids = [
  "subnet-7ed4d917", # data - databases - ca-central-1a
  "subnet-a93963d2", # data - databases - ca-central-1b
]

# Security group ID for ctl-data-prod RDS instance
rds_security_group_id = "sg-3d9c1b55"

# ------------------------------------------------------------------------------
# Secrets Manager ARNs
# ------------------------------------------------------------------------------
# Confirmed with INFRA team - these secrets exist in ca-primary (347084598518) account

# ARN of the Secrets Manager secret containing AES-256 encryption key
# Used to decrypt IP addresses from the database
encryption_key_secret_arn = "arn:aws:secretsmanager:ca-central-1:347084598518:secret:ca-prod/webchat-export-lambda/encryption-key-aFwoK2"

# ARN of the Secrets Manager secret containing MySQL database credentials
# JSON object with keys: host, port, database, username, password
db_credentials_secret_arn = "arn:aws:secretsmanager:ca-central-1:347084598518:secret:ca-prod/webchat-export-lambda/db-credentials-I0WePd"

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

# Lambda memory size in MB (3008MB = 1.7 vCPU for processing 96K records with parallel decryption)
lambda_memory_size = 3008

# CloudWatch log retention period in days
log_retention_days = 30

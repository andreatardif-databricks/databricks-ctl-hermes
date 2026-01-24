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
# data_vpc where the RDS instance is accessible

# VPC ID where Platform RDS is accessible
vpc_id = "vpc-48e3de21" # data_vpc

# Private subnet IDs for Lambda execution (must have RDS access)
subnet_ids = [
  "subnet-7ed4d917",
  "subnet-a93963d2",
]

# Security group ID that allows access to Platform RDS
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
# Provided by KHP for cross-account S3 bucket access

# KHP AWS account ID
khp_aws_account_id = "580357164695"

# KHP S3 bucket name for CSV delivery 
khp_s3_bucket_name = "ctls3bucket"

# S3 key prefix for CSV files
khp_s3_prefix = "ctl-webchat-2025-exports/"

# Cross-account IAM role ARN (to be provided by KHP)
khp_cross_account_role_arn = "arn:aws:iam::580357164695:role/CTLWebchatExportAccess"

# External ID for cross-account role assumption
khp_external_id = "ctl-khp-webchat-export-2025"

# ------------------------------------------------------------------------------
# Lambda Configuration (Defaults - can be adjusted if needed)
# ------------------------------------------------------------------------------

# Lambda timeout in seconds (5 minutes should be sufficient)
lambda_timeout = 300

# Lambda memory size in MB (3008MB = 1.7 vCPU for processing 96K records with parallel decryption)
lambda_memory_size = 3008

# CloudWatch log retention period in days
log_retention_days = 30

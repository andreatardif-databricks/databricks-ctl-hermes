# ==============================================================================
# TERRAFORM VARIABLES - uk-primary Account
# ==============================================================================
# This file contains the actual values for the MHI Data Export infrastructure
# Values marked as TBD must be confirmed with INFRA team or MHI
#
# DATA-1732: MHI Data Export Infrastructure

# ------------------------------------------------------------------------------
# Project & Environment (No changes needed)
# ------------------------------------------------------------------------------

project_name   = "hermes"
environment    = "uk-primary"
aws_region     = "eu-west-2"
aws_account_id = "115258851062"

# ------------------------------------------------------------------------------
# Common Tags (No changes needed)
# ------------------------------------------------------------------------------

common_tags = {
  Project     = "hermes"
  Environment = "uk-primary"
  ManagedBy   = "terraform"
  Repository  = "CrisisTextLine/hermes"
  Purpose     = "mhi-data-export"
}

# ------------------------------------------------------------------------------
# VPC Configuration
# ------------------------------------------------------------------------------
# TBD: Request from INFRA team - VPC where Aurora MySQL is accessible
# The Lambda needs to run in a VPC with connectivity to the Platform Aurora instance

# VPC ID where Aurora MySQL is accessible
vpc_id = "vpc-PLACEHOLDER" # TBD - from INFRA

# Private subnet IDs for Lambda execution (must have RDS access and NAT Gateway)
subnet_ids = [
  "subnet-PLACEHOLDER1", # TBD - from INFRA
  "subnet-PLACEHOLDER2", # TBD - from INFRA
]

# Security group ID that allows access to Aurora MySQL
rds_security_group_id = "sg-PLACEHOLDER" # TBD - from INFRA

# ------------------------------------------------------------------------------
# Secrets Manager ARNs
# ------------------------------------------------------------------------------
# TBD: Create or confirm existing secrets in uk-primary (115258851062) account
# The Lambda needs read-only access to DB credentials

# ARN of the Secrets Manager secret containing Aurora MySQL database credentials
# JSON object with keys: host, port, database, username, password
db_credentials_secret_arn = "arn:aws:secretsmanager:eu-west-2:115258851062:secret:PLACEHOLDER" # TBD - from INFRA

# ------------------------------------------------------------------------------
# MHI S3 Cross-Account Configuration
# ------------------------------------------------------------------------------
# TBD: Request from Edward (MHI) - cross-account S3 bucket access details
# MHI will create an IAM role that our Lambda can assume to write to their S3 bucket

# MHI AWS account ID
mhi_aws_account_id = "" # TBD - from Edward

# MHI S3 bucket name for Parquet delivery
mhi_s3_bucket_name = "" # TBD - from Edward

# S3 key prefix for Parquet files
mhi_s3_prefix = "ctl-data-exports/"

# Cross-account IAM role ARN (to be created by MHI)
mhi_cross_account_role_arn = "" # TBD - from Edward

# External ID for cross-account role assumption
mhi_external_id = "" # TBD - coordinate with Edward

# ------------------------------------------------------------------------------
# Lambda Configuration (Defaults - can be adjusted if needed)
# ------------------------------------------------------------------------------

# Lambda timeout in seconds (5 minutes should be sufficient)
lambda_timeout = 300

# Lambda memory size in MB (3008MB = 1.7 vCPU for Parquet processing)
lambda_memory_size = 3008

# CloudWatch log retention period in days
log_retention_days = 30

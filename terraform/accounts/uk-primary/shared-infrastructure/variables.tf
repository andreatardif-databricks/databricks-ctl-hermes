# ==============================================================================
# VARIABLE DEFINITIONS - uk-primary Account
# ==============================================================================

# ------------------------------------------------------------------------------
# Project & Environment
# ------------------------------------------------------------------------------

variable "project_name" {
  description = "Project name (hermes)"
  type        = string
  default     = "hermes"
}

variable "environment" {
  description = "Environment name (uk-primary)"
  type        = string
  default     = "uk-primary"
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "eu-west-2"
}

variable "aws_account_id" {
  description = "AWS account ID for uk-primary (115258851062)"
  type        = string
  default     = "115258851062"
}

# ------------------------------------------------------------------------------
# Common Tags
# ------------------------------------------------------------------------------

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    Environment = "uk-primary"
    ManagedBy   = "terraform"
    Repository  = "CrisisTextLine/hermes"
    Purpose     = "mhi-data-export"
  }
}

# ------------------------------------------------------------------------------
# VPC Configuration
# ------------------------------------------------------------------------------
# These values must be provided by INFRA team
# The Lambda needs to run in a VPC that has access to the Aurora MySQL instance

variable "vpc_id" {
  description = "VPC ID where Aurora MySQL is accessible (TBD - confirm with INFRA)"
  type        = string
  # Example: "vpc-0123456789abcdef0"
}

variable "subnet_ids" {
  description = "Private subnet IDs for Lambda execution (TBD - confirm with INFRA)"
  type        = list(string)
  # Example: ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
}

variable "rds_security_group_id" {
  description = "Security group ID that allows access to Aurora MySQL (TBD - confirm with INFRA)"
  type        = string
  # Example: "sg-0123456789abcdef0"
}

# ------------------------------------------------------------------------------
# Secrets Manager ARNs
# ------------------------------------------------------------------------------
# These secrets must exist in uk-primary account
# Confirm actual ARNs with INFRA team

variable "db_credentials_secret_arn" {
  description = "ARN of the Secrets Manager secret containing Aurora MySQL database credentials (TBD - confirm with INFRA)"
  type        = string
  # Example: "arn:aws:secretsmanager:eu-west-2:115258851062:secret:uk-primary/mhi-export/db-credentials-xxxxx"
  # JSON object with keys: host, port, database, username, password
}

# ------------------------------------------------------------------------------
# MHI S3 Cross-Account Configuration
# ------------------------------------------------------------------------------
# These values are provided by MHI for cross-account S3 bucket access
# Role ARN to be provided by Edward from MHI

variable "mhi_aws_account_id" {
  description = "MHI AWS account ID for cross-account S3 access (TBD - from Edward)"
  type        = string
  default     = ""
}

variable "mhi_s3_bucket_name" {
  description = "MHI S3 bucket name for Parquet delivery (TBD - from Edward)"
  type        = string
  default     = ""
}

variable "mhi_s3_prefix" {
  description = "S3 key prefix for Parquet files"
  type        = string
  default     = "ctl-data-exports/"
}

variable "mhi_cross_account_role_arn" {
  description = "ARN of the IAM role in MHI account to assume for S3 access (TBD - from Edward)"
  type        = string
  default     = ""
}

variable "mhi_external_id" {
  description = "External ID for cross-account role assumption (security measure)"
  type        = string
  default     = ""
  sensitive   = true
}

# ------------------------------------------------------------------------------
# Lambda Configuration
# ------------------------------------------------------------------------------

variable "lambda_timeout" {
  description = "Lambda function timeout in seconds (5 minutes for data export)"
  type        = number
  default     = 300
}

variable "lambda_memory_size" {
  description = "Lambda function memory size in MB (3008MB provides 1.7 vCPU for Parquet processing)"
  type        = number
  default     = 3008
}

variable "log_retention_days" {
  description = "CloudWatch log retention period in days"
  type        = number
  default     = 30
}

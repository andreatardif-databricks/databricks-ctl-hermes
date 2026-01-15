# ==============================================================================
# VARIABLE DEFINITIONS - ca-primary Account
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
  description = "Environment name (ca-primary)"
  type        = string
  default     = "ca-primary"
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "ca-central-1"
}

variable "aws_account_id" {
  description = "AWS account ID for ca-primary (347084598518)"
  type        = string
  default     = "347084598518"
}

# ------------------------------------------------------------------------------
# Common Tags
# ------------------------------------------------------------------------------

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    Environment = "ca-primary"
    ManagedBy   = "terraform"
    Repository  = "CrisisTextLine/hermes"
    Purpose     = "khp-webchat-export"
  }
}

# ------------------------------------------------------------------------------
# VPC Configuration
# ------------------------------------------------------------------------------
# These values must be provided by INFRA team
# The Lambda needs to run in a VPC that has access to the Platform RDS instance

variable "vpc_id" {
  description = "VPC ID where Platform RDS is accessible (TBD - confirm with INFRA)"
  type        = string
  # Example: "vpc-0123456789abcdef0"
}

variable "subnet_ids" {
  description = "Private subnet IDs for Lambda execution (TBD - confirm with INFRA)"
  type        = list(string)
  # Example: ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
}

variable "rds_security_group_id" {
  description = "Security group ID that allows access to Platform RDS (TBD - confirm with INFRA)"
  type        = string
  # Example: "sg-0123456789abcdef0"
}

# ------------------------------------------------------------------------------
# Secrets Manager ARNs
# ------------------------------------------------------------------------------
# These secrets must exist in ca-primary account
# Confirm actual ARNs with INFRA team

variable "encryption_key_secret_arn" {
  description = "ARN of the Secrets Manager secret containing AES-256 encryption key for IP address decryption (TBD - confirm with INFRA)"
  type        = string
  # Example: "arn:aws:secretsmanager:ca-central-1:347084598518:secret:platform/encryption-key-xxxxx"
}

variable "db_credentials_secret_arn" {
  description = "ARN of the Secrets Manager secret containing MySQL database credentials (TBD - confirm with INFRA)"
  type        = string
  # Example: "arn:aws:secretsmanager:ca-central-1:347084598518:secret:platform/db-credentials-xxxxx"
}

# ------------------------------------------------------------------------------
# KHP S3 Cross-Account Configuration
# ------------------------------------------------------------------------------
# These values are provided by KHP for cross-account S3 bucket access

variable "khp_aws_account_id" {
  description = "KHP AWS account ID for cross-account S3 access"
  type        = string
  default     = "580357164695"
}

variable "khp_s3_bucket_name" {
  description = "KHP S3 bucket name for CSV delivery"
  type        = string
  default     = "ctls3bucket"
}

variable "khp_s3_prefix" {
  description = "S3 key prefix for CSV files"
  type        = string
  default     = ""
}

variable "khp_cross_account_role_arn" {
  description = "ARN of the IAM role in KHP account to assume for S3 access"
  type        = string
  default     = ""
}

variable "khp_external_id" {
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
  description = "Lambda function memory size in MB (3008MB provides 1.7 vCPU for parallel processing of 96K records)"
  type        = number
  default     = 3008
}

variable "log_retention_days" {
  description = "CloudWatch log retention period in days"
  type        = number
  default     = 30
}

# terraform/bootstrap/data-sandbox/variables.tf

variable "aws_profile" {
  description = "AWS profile to use for authentication"
  type        = string
  default     = "data-sandbox"
}

variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name of the project - used for resource naming"
  type        = string
  default     = "hermes"
  
  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "Project name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Environment name - used for resource naming and tagging"
  type        = string
  default     = "data-sandbox"
  
  validation {
    condition = contains([
      "data-sandbox", 
      "ctl-staging", 
      "ctl-databricks"
    ], var.environment)
    error_message = "Environment must be one of: data-sandbox, ctl-staging, ctl-databricks."
  }
}

variable "s3_bucket_name" {
  description = "Name for the S3 bucket storing Terraform state (optional - will be auto-generated if not provided)"
  type        = string
  default     = null
}

variable "dynamodb_table_name" {
  description = "Name for the DynamoDB table for state locking (optional - will be auto-generated if not provided)"
  type        = string
  default     = null
}

variable "enable_s3_versioning" {
  description = "Enable versioning on the S3 bucket"
  type        = bool
  default     = true
}

variable "s3_lifecycle_rules" {
  description = "Lifecycle rules for the S3 bucket to manage old state files"
  type = list(object({
    id                                     = string
    enabled                               = bool
    noncurrent_version_expiration_days    = number
    abort_incomplete_multipart_upload_days = number
  }))
  default = [
    {
      id                                     = "cleanup_old_versions"
      enabled                               = true
      noncurrent_version_expiration_days    = 90
      abort_incomplete_multipart_upload_days = 7
    }
  ]
}

variable "dynamodb_billing_mode" {
  description = "DynamoDB billing mode (PROVISIONED or PAY_PER_REQUEST)"
  type        = string
  default     = "PAY_PER_REQUEST"
  
  validation {
    condition     = contains(["PROVISIONED", "PAY_PER_REQUEST"], var.dynamodb_billing_mode)
    error_message = "DynamoDB billing mode must be either PROVISIONED or PAY_PER_REQUEST."
  }
}

variable "dynamodb_read_capacity" {
  description = "DynamoDB read capacity units (only used when billing_mode is PROVISIONED)"
  type        = number
  default     = 5
}

variable "dynamodb_write_capacity" {
  description = "DynamoDB write capacity units (only used when billing_mode is PROVISIONED)"
  type        = number
  default     = 5
}

variable "enable_point_in_time_recovery" {
  description = "Enable point in time recovery for DynamoDB table"
  type        = bool
  default     = false
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "s3_force_destroy" {
  description = "Allow Terraform to destroy the S3 bucket even if it contains objects (use with caution!)"
  type        = bool
  default     = false
}

variable "kms_key_deletion_window" {
  description = "Number of days to retain KMS key before deletion (7-30 days)"
  type        = number
  default     = 10
  
  validation {
    condition     = var.kms_key_deletion_window >= 7 && var.kms_key_deletion_window <= 30
    error_message = "KMS key deletion window must be between 7 and 30 days."
  }
}

variable "enable_kms_encryption" {
  description = "Use KMS encryption for S3 bucket instead of AES256"
  type        = bool
  default     = false
}

# IAM and GitHub Actions Configuration
variable "create_github_oidc_provider" {
  description = "Create OIDC provider for GitHub Actions authentication"
  type        = bool
  default     = true
}

variable "github_repo" {
  description = "GitHub repository in format 'owner/repo' for OIDC trust relationship"
  type        = string
  default     = null
}

variable "use_admin_policy" {
  description = "Use AdministratorAccess policy for deployment role (less secure but simpler)"
  type        = bool
  default     = false
}

variable "additional_trusted_arns" {
  description = "Additional ARNs that can assume the deployment role"
  type        = list(string)
  default     = []
}
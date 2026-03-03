# terraform/bootstrap/us-staging/variables.tf

variable "aws_profile" {
  description = "AWS profile to use for local authentication (leave empty for CI/OIDC credentials)"
  type        = string
  default     = ""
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
  default     = "us-staging"

  validation {
    condition = contains([
      "data-sandbox",
      "us-staging",
      "ctl-databricks"
    ], var.environment)
    error_message = "Environment must be one of: data-sandbox, us-staging, ctl-databricks."
  }
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "use_admin_policy" {
  description = "Use AdministratorAccess policy for deployment role (less secure but simpler)"
  type        = bool
  default     = false
}

# S3 Configuration
variable "s3_bucket_name" {
  description = "Name for the S3 bucket storing Terraform state (optional - will be auto-generated if not provided)"
  type        = string
  default     = null
}

variable "enable_s3_versioning" {
  description = "Enable versioning on the S3 bucket"
  type        = bool
  default     = true
}

variable "enable_s3_lifecycle" {
  description = "Enable lifecycle rules for the S3 bucket"
  type        = bool
  default     = true
}

variable "s3_noncurrent_version_expiration_days" {
  description = "Days after which noncurrent versions are deleted"
  type        = number
  default     = 90
}

# KMS Configuration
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

# GitHub Actions OIDC Configuration
variable "create_github_oidc_provider" {
  description = "Create OIDC provider for GitHub Actions authentication"
  type        = bool
  default     = true
}

variable "github_org" {
  description = "GitHub organization name (e.g., 'CrisisTextLine')"
  type        = string
  default     = "CrisisTextLine"
}

variable "github_repos" {
  description = "List of GitHub repository names that can assume this role"
  type        = list(string)
  default     = ["alchemy", "hermes"]
}

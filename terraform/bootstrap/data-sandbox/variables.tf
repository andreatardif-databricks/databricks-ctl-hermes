# terraform/bootstrap/data-sandbox/variables.tf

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

variable "enable_s3_versioning" {
  description = "Enable versioning on the S3 bucket"
  type        = bool
  default     = true
}

variable "s3_lifecycle_rules" {
  description = "Lifecycle rules for the S3 bucket to manage old state files"
  type = list(object({
    id                                     = string
    enabled                                = bool
    noncurrent_version_expiration_days     = number
    abort_incomplete_multipart_upload_days = number
  }))
  default = [
    {
      id                                     = "cleanup_old_versions"
      enabled                                = true
      noncurrent_version_expiration_days     = 90
      abort_incomplete_multipart_upload_days = 7
    }
  ]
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

variable "github_org" {
  description = "GitHub organization name (e.g., 'CrisisTextLine')"
  type        = string
  default     = "CrisisTextLine"
}

variable "github_repos" {
  description = "List of GitHub repository names that can assume this role"
  type        = list(string)
  default     = ["hermes"]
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

# External Data Plane Access Configuration
# No additional variables needed - using direct trust relationship

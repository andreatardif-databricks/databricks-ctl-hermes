# terraform/bootstrap/preprod/variables.tf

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
  default     = "preprod"

  validation {
    condition = contains([
      "preprod",
      "data-sandbox",
      "ctl-stage",
      "ctl-databricks"
    ], var.environment)
    error_message = "Environment must be one of: preprod, data-sandbox, ctl-stage, ctl-databricks."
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

# Databricks Workspace Configuration
variable "databricks_workspace_ctl_dev" {
  description = "Databricks workspace name for the ctl-dev environment"
  type        = string
  default     = "ctl-dev"
}

variable "databricks_workspace_ctl_stage" {
  description = "Databricks workspace name for the ctl-stage environment"
  type        = string
  default     = "ctl-stage"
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

variable "s3_force_destroy" {
  description = "Allow Terraform to destroy the S3 bucket even if it contains objects (use with caution!)"
  type        = bool
  default     = false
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
  description = "Whether to create GitHub OIDC module (IAM role and optionally OIDC provider)"
  type        = bool
  default     = true
}

variable "create_oidc_provider" {
  description = "Whether to create the OIDC provider resource. Set to false if the GitHub OIDC provider already exists in the account."
  type        = bool
  default     = true
}

variable "github_org" {
  description = "GitHub organization name for OIDC authentication"
  type        = string
  default     = "CrisisTextLine"
}

variable "github_repos" {
  description = "List of GitHub repository names that can assume this role"
  type        = list(string)
  default     = ["hermes"]
}

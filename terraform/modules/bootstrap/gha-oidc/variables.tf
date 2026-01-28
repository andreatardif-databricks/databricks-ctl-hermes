# ==============================================================================
# BOOTSTRAP GHA OIDC MODULE - VARIABLES
# ==============================================================================
# Wrapper module for GitHub Actions OIDC authentication with standard
# bootstrap management permissions.

variable "name_prefix" {
  description = "Prefix for resource names (e.g., 'hermes-us-east-1')"
  type        = string
}

variable "project_name" {
  description = "Project name used for resource naming and policies"
  type        = string
}

variable "environment" {
  description = "Environment name (e.g., 'us-staging', 'shared-infra')"
  type        = string
}

variable "region" {
  description = "AWS region"
  type        = string
}

variable "account_id" {
  description = "AWS account ID"
  type        = string
}

variable "github_org" {
  description = "GitHub organization name (e.g., 'CrisisTextLine')"
  type        = string
}

variable "github_repos" {
  description = "List of GitHub repository names that can assume this role"
  type        = list(string)
}

# ------------------------------------------------------------------------------
# State Bucket Configuration
# ------------------------------------------------------------------------------

variable "is_state_bucket_owner" {
  description = "Whether this account owns the terraform state bucket (true for shared-infra, false for others)"
  type        = bool
  default     = false
}

variable "state_bucket_name" {
  description = "Name of the terraform state bucket (for cross-account access)"
  type        = string
}

# ------------------------------------------------------------------------------
# Optional Features
# ------------------------------------------------------------------------------

variable "create_oidc_provider" {
  description = "Whether to create a new OIDC provider. Set to false if it already exists in the account."
  type        = bool
  default     = true
}

variable "enable_kms_management" {
  description = "Whether to include KMS management permissions (for accounts with their own state bucket encryption)"
  type        = bool
  default     = false
}

variable "enable_secrets_management" {
  description = "Whether to include Secrets Manager lifecycle permissions for managing bootstrap secrets"
  type        = bool
  default     = true
}

variable "additional_policy_statements" {
  description = "Additional IAM policy statements to include"
  type = list(object({
    Sid       = string
    Effect    = string
    Action    = list(string)
    Resource  = any
    Condition = optional(any)
  }))
  default = []
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

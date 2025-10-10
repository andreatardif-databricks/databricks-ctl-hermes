# ==============================================================================
# GITHUB OIDC MODULE VARIABLES
# ==============================================================================

variable "name_prefix" {
  description = "Prefix for resource names (e.g., 'hermes-data-sandbox')"
  type        = string
}

variable "github_repo" {
  description = "GitHub repository in format 'owner/repo' that can assume this role"
  type        = string

  validation {
    condition     = can(regex("^[^/]+/[^/]+$", var.github_repo))
    error_message = "github_repo must be in format 'owner/repo'"
  }
}

variable "iam_policy_json" {
  description = "IAM policy JSON document defining permissions for the GitHub Actions role"
  type        = string
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# ==============================================================================
# GITHUB OIDC MODULE VARIABLES
# ==============================================================================

variable "name_prefix" {
  description = "Prefix for resource names (e.g., 'hermes-data-sandbox')"
  type        = string
}

variable "github_org" {
  description = "GitHub organization name (e.g., 'CrisisTextLine')"
  type        = string
}

variable "github_repo" {
  description = "GitHub repository name (e.g., 'hermes'). The full path will be constructed as 'github_org/github_repo'"
  type        = string
}

variable "iam_policy_json" {
  description = "IAM policy JSON document defining permissions for the GitHub Actions role"
  type        = string
}

variable "create_oidc_provider" {
  description = "Whether to create a new OIDC provider. Set to false if the GitHub OIDC provider already exists in the account (only one can exist per AWS account)."
  type        = bool
  default     = true
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

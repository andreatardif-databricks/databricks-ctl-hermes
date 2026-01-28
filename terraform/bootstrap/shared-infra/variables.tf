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
}

variable "environment" {
  description = "Environment name - used for resource naming and tagging"
  type        = string
  default     = "shared-infra"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "use_admin_policy" {
  description = "Use AdministratorAccess policy for Spacelift role (less secure but simpler)"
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
  default     = ["hermes"]
}

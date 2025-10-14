# terraform/bootstrap/ctl-databricks/variables.tf

variable "aws_profile" {
  description = "AWS profile to use for authentication"
  type        = string
  default     = "ctl-databricks"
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
  default     = "ctl-databricks"

  validation {
    condition = contains([
      "data-sandbox",
      "ctl-staging",
      "ctl-databricks"
    ], var.environment)
    error_message = "Environment must be one of: data-sandbox, ctl-staging, ctl-databricks."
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

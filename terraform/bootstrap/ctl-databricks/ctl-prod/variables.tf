# ==============================================================================
# INPUT VARIABLES
# ==============================================================================

variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "us-east-1"
}

variable "workspace_name" {
  description = "Databricks workspace name (e.g., ctl-prod)"
  type        = string
}

variable "region" {
  description = "AWS region for naming conventions"
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project   = "hermes"
    ManagedBy = "terraform"
  }
}

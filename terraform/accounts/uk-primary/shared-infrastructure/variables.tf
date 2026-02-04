# ==============================================================================
# VARIABLE DEFINITIONS - uk-primary Account
# ==============================================================================

# ------------------------------------------------------------------------------
# Project & Environment
# ------------------------------------------------------------------------------

variable "project_name" {
  description = "Project name (hermes)"
  type        = string
  default     = "hermes"
}

variable "environment" {
  description = "Environment name (uk-primary)"
  type        = string
  default     = "uk-primary"
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "eu-west-2"
}

variable "aws_account_id" {
  description = "AWS account ID for uk-primary (115258851062)"
  type        = string
  default     = "115258851062"
}

# ------------------------------------------------------------------------------
# Common Tags
# ------------------------------------------------------------------------------

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    Environment = "uk-primary"
    ManagedBy   = "terraform"
    Repository  = "CrisisTextLine/hermes"
    Purpose     = "mhi-data-export"
  }
}

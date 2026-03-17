# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "hermes"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

# ==============================================================================
# AWS CONFIGURATION
# ==============================================================================

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

# ==============================================================================
# DATABRICKS WORKSPACE CONFIGURATION
# ==============================================================================

variable "databricks_workspace_ctl_prod" {
  description = "Databricks workspace name for the ctl-prod environment"
  type        = string
  default     = "ctl-prod"
}

# ==============================================================================
# DATABRICKS UNITY CATALOG
# ==============================================================================

variable "ctl_prod_uc_storage_credential_role_arn" {
  description = "ARN of the Unity Catalog storage credential IAM role (ctl-databricks account, 135624721198) for cross-account S3 read access to the prod redpanda bucket"
  type        = string
  default     = null
}

# ==============================================================================
# COMMON TAGS
# ==============================================================================

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    Environment = "prod"
    ManagedBy   = "terraform"
  }
}

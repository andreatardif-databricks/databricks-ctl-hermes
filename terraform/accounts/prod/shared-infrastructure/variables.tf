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
# CONVERSATION SIMULATOR CONFIGURATION
# ==============================================================================

variable "workspace_name" {
  description = "Databricks workspace name (e.g., ctl-prod). Used for SSM parameter paths and secret names."
  type        = string
}

# ==============================================================================
# API GATEWAY CONFIGURATION
# ==============================================================================

variable "stages" {
  description = "Map of stage configurations. Key is stage name (e.g., prod), value contains logging settings."
  type = map(object({
    description        = optional(string, "")
    logging_level      = optional(string, "OFF")
    data_trace_enabled = optional(bool, false)
    metrics_enabled    = optional(bool, true)
  }))
}

# ==============================================================================
# DATADOG CONFIGURATION
# ==============================================================================

variable "datadog_forwarder_name" {
  description = "Name of the Datadog Forwarder Lambda function for log forwarding. Convention: $${account_name}-datadog-logs-forwarder"
  type        = string
  default     = ""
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

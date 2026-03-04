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
  default     = "preprod"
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

variable "workspace_name" {
  description = "Databricks workspace name (e.g., ctl-dev). Used for SSM parameter paths and secret names."
  type        = string
}

# ==============================================================================
# API GATEWAY CONFIGURATION
# ==============================================================================

variable "stages" {
  description = "Map of stage configurations. Key is stage name (e.g., dev, staging, prod), value contains logging settings."
  type = map(object({
    description = optional(string, "")
    # Execution logging configuration
    logging_level      = optional(string, "OFF") # OFF, ERROR, INFO
    data_trace_enabled = optional(bool, false)   # Log request/response data (causes buffering)
    metrics_enabled    = optional(bool, true)    # CloudWatch metrics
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
# DATABRICKS UNITY CATALOG
# ==============================================================================

variable "ctl_dev_uc_storage_credential_role_arn" {
  description = "ARN of the Unity Catalog storage credential IAM role (ctl-databricks account, 135624721198) for cross-account S3 read access to the preprod redpanda bucket"
  type        = string
}

variable "ctl_stage_uc_storage_credential_role_arn" {
  description = "ARN of the Unity Catalog storage credential IAM role (us-staging account, 092841053073) for cross-account S3 read access to the preprod ctl-stage redpanda bucket"
  type        = string
}

# ==============================================================================
# COMMON TAGS
# ==============================================================================

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    Environment = "preprod"
    ManagedBy   = "terraform"
    Component   = "convosim-api"
  }
}

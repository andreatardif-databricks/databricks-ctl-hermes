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

variable "workspace_name" {
  description = "Databricks workspace name (e.g., ctl-dev). Used for SSM parameter paths and secret names."
  type        = string
}

# ==============================================================================
# API GATEWAY CONFIGURATION
# ==============================================================================

variable "stages" {
  description = "Map of stage configurations. Key is stage name (e.g., dev, staging, prod), value contains Lambda host and logging settings."
  type = map(object({
    lambda_host = string # Lambda Function URL host (without https://)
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

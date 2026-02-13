# ==============================================================================
# API GATEWAY MODULE VARIABLES
# ==============================================================================

# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "api_name" {
  description = "API Gateway name (e.g., convosim-api)"
  type        = string
}

variable "stages" {
  description = "Map of stage configurations. Key is stage name (e.g., dev, staging, prod), value contains Lambda host and logging settings."
  type = map(object({
    lambda_host = string # Lambda Function URL host (without https://)
    description = optional(string, "")
    # Execution logging configuration
    logging_level      = optional(string, "OFF") # OFF, ERROR, INFO
    data_trace_enabled = optional(bool, false)   # Log request/response data
    metrics_enabled    = optional(bool, true)    # CloudWatch metrics
  }))
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# ==============================================================================
# OPTIONAL VARIABLES
# ==============================================================================

variable "api_description" {
  description = "Description of the API Gateway"
  type        = string
  default     = ""
}

variable "integration_timeout_milliseconds" {
  description = "Integration timeout in milliseconds (max 29000 for REST API)"
  type        = number
  default     = 29000
}

variable "datadog_forwarder_name" {
  description = "Name of the Datadog Forwarder Lambda function. When set, creates subscription filters to forward all log groups to Datadog. Convention: $${account_name}-datadog-logs-forwarder"
  type        = string
  default     = ""
}

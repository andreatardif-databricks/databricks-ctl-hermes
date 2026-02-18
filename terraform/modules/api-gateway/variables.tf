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

variable "lambda_invoke_arn" {
  description = "Invoke ARN of the Lambda function for AWS_PROXY integration"
  type        = string
}

variable "lambda_function_name" {
  description = "Name of the Lambda function (for aws_lambda_permission)"
  type        = string
}

variable "stages" {
  description = "Map of stage configurations. Key is stage name (e.g., dev, staging, prod), value contains logging settings."
  type = map(object({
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

variable "datadog_forwarder_name" {
  description = "Name of the Datadog Forwarder Lambda function. When set, creates subscription filters to forward all log groups to Datadog. Convention: $${account_name}-datadog-logs-forwarder"
  type        = string
  default     = ""
}

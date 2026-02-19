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

# ==============================================================================
# API KEY VARIABLES
# ==============================================================================

variable "api_keys" {
  description = "List of API keys to create and associate with the usage plan. When non-empty, api_key_required is enabled on the ANY method."
  type = list(object({
    name        = string
    description = optional(string, "")
  }))
  default = []
}

variable "usage_plan_name" {
  description = "Name for the API Gateway usage plan. Defaults to var.api_name if not set."
  type        = string
  default     = ""
}

variable "usage_plan_throttle" {
  description = "Throttle settings for the usage plan."
  type = object({
    rate_limit  = optional(number, 100)
    burst_limit = optional(number, 200)
  })
  default = {}
}

variable "usage_plan_quota" {
  description = "Quota settings for the usage plan. Set to null to disable quotas."
  type = object({
    limit  = number
    period = string # DAY, WEEK, MONTH
  })
  default = null
}

variable "api_key_secret_name_prefix" {
  description = "When set, creates a Secrets Manager secret per API key with name: prefix/key-name (e.g., convosim/api-gateway/keys/my-key)"
  type        = string
  default     = ""
}

variable "routes" {
  description = "Explicit API routes. When non-empty, replaces the {proxy+} catch-all."
  type = list(object({
    path   = string # e.g., "api/v2/texter_simulator" (no leading slash)
    method = string # e.g., "POST"
  }))
  default = []
}

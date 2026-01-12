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
  description = "Map of stage configurations. Key is stage name (e.g., dev, staging, prod), value contains Lambda Function URL."
  type = map(object({
    lambda_function_url = string
    description         = optional(string, "")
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

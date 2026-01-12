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

variable "integration_uri" {
  description = "Target URI for the HTTP proxy integration (e.g., Lambda Function URL)"
  type        = string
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

variable "stage_name" {
  description = "Name of the API Gateway stage"
  type        = string
  default     = "prod"
}

variable "integration_timeout_milliseconds" {
  description = "Integration timeout in milliseconds (max 29000 for REST API)"
  type        = number
  default     = 29000
}

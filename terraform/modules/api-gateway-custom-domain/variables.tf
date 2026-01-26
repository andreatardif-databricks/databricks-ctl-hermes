# ==============================================================================
# API GATEWAY CUSTOM DOMAIN MODULE - VARIABLES
# ==============================================================================

variable "domain_name" {
  description = "Custom domain name for the API Gateway"
  type        = string
}

variable "certificate_arn" {
  description = "ARN of the ACM certificate (must be validated)"
  type        = string
}

variable "rest_api_id" {
  description = "ID of the REST API Gateway"
  type        = string
}

variable "stage_name" {
  description = "API Gateway stage name to map"
  type        = string
}

variable "base_path" {
  description = "Base path for the mapping (empty string for root)"
  type        = string
  default     = ""
}

variable "endpoint_type" {
  description = "Endpoint type: REGIONAL or EDGE"
  type        = string
  default     = "REGIONAL"
  validation {
    condition     = contains(["REGIONAL", "EDGE"], var.endpoint_type)
    error_message = "Endpoint type must be REGIONAL or EDGE."
  }
}

variable "common_tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

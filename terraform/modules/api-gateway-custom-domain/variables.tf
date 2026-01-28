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

variable "security_policy" {
  description = "TLS security policy for the custom domain. TLS_1_2 is recommended."
  type        = string
  default     = "TLS_1_2"
  validation {
    condition     = contains(["TLS_1_0", "TLS_1_2"], var.security_policy)
    error_message = "Security policy must be TLS_1_0 or TLS_1_2."
  }
}

variable "common_tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

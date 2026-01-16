# ==============================================================================
# AWS CONFIGURATION
# ==============================================================================

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

# ==============================================================================
# API GATEWAY CONFIGURATION
# ==============================================================================

variable "stages" {
  description = "Map of stage configurations. Key is stage name (e.g., dev, staging, prod), value contains Lambda host."
  type = map(object({
    lambda_host = string # Lambda Function URL host (without https://)
    description = optional(string, "")
  }))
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

variable "vpc_arn" {
  description = "ARN of the VPC for resource restrictions"
  type        = string
  default     = "*"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS VARIABLES
# ==============================================================================

variable "chimera_account_id" {
  description = "AWS Account ID where the chimera database resides"
  type        = string
  default     = ""  # To be filled in with actual chimera account ID
}

variable "chimera_environment" {
  description = "Environment name in chimera account (e.g., 'dev', 'preprod')"
  type        = string
  default     = "dev"
}

variable "chimera_external_id" {
  description = "External ID for secure cross-account access to chimera database"
  type        = string
  default     = "hermes-sandbox-chimera-access"
}

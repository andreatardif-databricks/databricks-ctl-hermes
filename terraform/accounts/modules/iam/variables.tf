variable "estuary_account_id" {
  description = "Estuary's AWS account ID for cross-account access"
  type        = string
}

variable "estuary_external_id" {
  description = "External ID for Estuary cross-account role assumption"
  type        = string
}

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
# WEB IDENTITY FEDERATION VARIABLES
# ==============================================================================

variable "oidc_provider_arn" {
  description = "ARN of the OIDC provider for web identity federation"
  type        = string
  default     = null
}

variable "estuary_oidc_condition_key" {
  description = "OIDC condition key for Estuary authentication"
  type        = string
  default     = "estuary.dev/254173918aebab9c.dp.estuary-data.com/"
}

variable "estuary_oidc_subject_condition" {
  description = "OIDC subject condition for Estuary authentication"
  type        = string
  default     = "Crisis_Text_Line/*"
}

variable "data_bucket_arn" {
  description = "ARN of the S3 bucket for data storage"
  type        = string
  default     = null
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

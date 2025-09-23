# terraform/accounts/modules/lambda/variables.tf

variable "chimera_external_id" {
  description = "External ID for cross-account access"
  type        = string
  default     = "hermes-sandbox-chimera-access"
}

variable "chimera_db_endpoint" {
  description = "Chimera database endpoint"
  type        = string
  default     = "shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
}

variable "chimera_db_user" {
  description = "Chimera database user"
  type        = string
  default     = "chimera_data_eng_ro"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Environment = "data-sandbox"
    Project     = "hermes"
    ManagedBy   = "terraform"
  }
}

variable "lambda_subnet_ids" {
  description = "Subnet IDs for Lambda VPC configuration (optional)"
  type        = list(string)
  default     = []
}

variable "lambda_security_group_ids" {
  description = "Security group IDs for Lambda VPC configuration (optional)"
  type        = list(string)
  default     = []
}

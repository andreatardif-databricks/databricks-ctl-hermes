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

# ==============================================================================
# CHIMERA FIELD-LEVEL ENCRYPTION KMS ACCESS
# ==============================================================================

variable "chimera_field_encryption_key_arns" {
  description = "List of KMS key ARNs for Chimera per-affiliate field-encryption keys. When provided, an IAM policy granting Decrypt + DescribeKey is created and attached to the chimera DB access role."
  type        = list(string)
  default     = []
}

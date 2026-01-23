# ==============================================================================
# KMS MODULE VARIABLES
# ==============================================================================

variable "description" {
  description = "Description of the KMS key"
  type        = string
}

variable "alias_name" {
  description = "Alias name for the KMS key (without 'alias/' prefix)"
  type        = string
}

variable "deletion_window_in_days" {
  description = "Duration in days after which the key is deleted after destruction (7-30)"
  type        = number
  default     = 7

  validation {
    condition     = var.deletion_window_in_days >= 7 && var.deletion_window_in_days <= 30
    error_message = "Deletion window must be between 7 and 30 days."
  }
}

variable "enable_key_rotation" {
  description = "Enable automatic annual key rotation"
  type        = bool
  default     = true
}

variable "cross_account_decrypt_arns" {
  description = "List of IAM ARNs (roles/users) from other accounts to grant decrypt access"
  type        = list(string)
  default     = []
}

variable "additional_admin_arns" {
  description = "Additional IAM ARNs to grant full key administration access"
  type        = list(string)
  default     = []
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "purpose_tag" {
  description = "Purpose tag value for the KMS key"
  type        = string
  default     = "encryption"
}

# ==============================================================================
# AWS SECRETS MANAGER MODULE VARIABLES
# ==============================================================================

variable "secret_name" {
  description = "Name of the secret in AWS Secrets Manager"
  type        = string
}

variable "secret_description" {
  description = "Description of the secret"
  type        = string
  default     = ""
}

variable "secret_value" {
  description = "The secret value to store (will be stored as JSON string)"
  type        = string
  sensitive   = true
}

variable "recovery_window_days" {
  description = "Number of days to retain secret before permanent deletion (0-30, 0 means immediate deletion)"
  type        = number
  default     = 30

  validation {
    condition     = var.recovery_window_days >= 0 && var.recovery_window_days <= 30
    error_message = "Recovery window must be between 0 and 30 days."
  }
}

variable "ignore_secret_changes" {
  description = "Whether to ignore changes to secret value after initial creation. Set to false if you want Terraform to manage secret updates."
  type        = bool
  default     = false
}

variable "purpose_tag" {
  description = "Purpose tag for the secret"
  type        = string
  default     = "secrets-management"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "cross_account_read_principals" {
  description = "List of IAM ARNs (roles/users) to grant cross-account read access to this secret"
  type        = list(string)
  default     = []
}

variable "kms_key_id" {
  description = "KMS key ID or ARN to encrypt the secret. Required for cross-account access (default AWS-managed key doesn't support cross-account)."
  type        = string
  default     = null
}

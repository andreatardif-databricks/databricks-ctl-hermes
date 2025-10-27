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

variable "create_kms_key" {
  description = "Whether to create a KMS key for encrypting the secret"
  type        = bool
  default     = false
}

variable "kms_key_id" {
  description = "KMS key ID to use for encryption (if not creating a new key). If null, uses AWS managed key."
  type        = string
  default     = null
}

variable "kms_deletion_window_days" {
  description = "KMS key deletion window in days (7-30)"
  type        = number
  default     = 10

  validation {
    condition     = var.kms_deletion_window_days >= 7 && var.kms_deletion_window_days <= 30
    error_message = "KMS key deletion window must be between 7 and 30 days."
  }
}

variable "enable_key_rotation" {
  description = "Enable automatic KMS key rotation"
  type        = bool
  default     = true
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

variable "enable_rotation" {
  description = "Enable automatic secret rotation"
  type        = bool
  default     = false
}

variable "rotation_lambda_arn" {
  description = "ARN of the Lambda function to use for secret rotation"
  type        = string
  default     = null
}

variable "rotation_days" {
  description = "Number of days between automatic rotations"
  type        = number
  default     = 30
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

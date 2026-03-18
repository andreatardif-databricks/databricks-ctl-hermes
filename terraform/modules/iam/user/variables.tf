variable "name" {
  description = "IAM user name"
  type        = string
}

variable "path" {
  description = "The path to the user. For more information about paths, see IAM Identifiers in the IAM User Guide. Example: /service-accounts/"
  type        = string
  default     = "/"
}

variable "policy_arns" {
  description = "Map of IAM policy ARNs to attach to the user. Keys are used as static identifiers for for_each."
  type        = map(string)
  default     = {}
}

variable "inline_policies" {
  description = "Map of inline policy names to policy documents (JSON). Use for user-specific policies that shouldn't be reused."
  type        = map(string)
  default     = {}
}

variable "tags" {
  description = "Tags to apply to the IAM user and secrets"
  type        = map(string)
  default     = {}
}

variable "secret_path" {
  description = "Path prefix for secrets in Secrets Manager. The full secret name will be {secret_path}/{name}/access-key-id and {secret_path}/{name}/secret-access-key"
  type        = string
  default     = "iam-users"
}

variable "secret_recovery_window_in_days" {
  description = "Number of days that AWS Secrets Manager waits before deleting secrets. Set to 0 for immediate deletion (useful for dev environments)."
  type        = number
  default     = 7

  validation {
    condition     = var.secret_recovery_window_in_days >= 0 && var.secret_recovery_window_in_days <= 30
    error_message = "Recovery window must be between 0 and 30 days."
  }
}

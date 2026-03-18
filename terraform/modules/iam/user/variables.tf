variable "name" {
  description = "IAM user name"
  type        = string
}

variable "create_user" {
  description = "Whether to create a new IAM user. Set false to attach policies to an existing user."
  type        = bool
  default     = true
}

variable "existing_user_name" {
  description = "Existing IAM user name to target when create_user is false."
  type        = string
  default     = null

  validation {
    condition     = var.create_user || (var.existing_user_name != null && length(trim(var.existing_user_name)) > 0)
    error_message = "When create_user is false, existing_user_name must be provided."
  }
}

variable "create_access_key" {
  description = "Whether to create an IAM access key and store it in Secrets Manager."
  type        = bool
  default     = true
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

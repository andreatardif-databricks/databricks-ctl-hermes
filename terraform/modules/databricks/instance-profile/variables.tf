# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "name" {
  type        = string
  description = "Name of the IAM role and instance profile. Convention: {project}-{s3_environment}-{workspace}-ingestion-instance-profile"

  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9_-]*$", var.name))
    error_message = "Name must start with a letter or digit and contain only letters, digits, hyphens, and underscores."
  }
}

variable "policy_arns" {
  type        = map(string)
  description = "Map of policy names to IAM managed policy ARNs to attach to the instance profile role"

  validation {
    condition     = alltrue([for k, v in var.policy_arns : can(regex("^arn:aws:iam::", v))])
    error_message = "All values must be valid IAM policy ARNs (arn:aws:iam::...)."
  }
}

# ==============================================================================
# OPTIONAL VARIABLES
# ==============================================================================

variable "is_meta_instance_profile" {
  type        = bool
  description = "Whether this is a meta instance profile that can be used to create other instance profiles"
  default     = false
}

variable "tags" {
  type        = map(string)
  description = "Tags to apply to the IAM role and instance profile"
  default     = {}
}

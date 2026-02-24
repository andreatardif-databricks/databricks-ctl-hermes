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

variable "s3_read_bucket_arns" {
  type        = list(string)
  description = "List of S3 bucket ARNs (without /*) that this instance profile will have read access to"

  validation {
    condition     = alltrue([for arn in var.s3_read_bucket_arns : can(regex("^arn:aws:s3:::", arn))])
    error_message = "All entries must be valid S3 bucket ARNs (arn:aws:s3:::bucket-name)."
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

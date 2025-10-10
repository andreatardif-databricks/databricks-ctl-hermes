# ==============================================================================
# ECR MODULE VARIABLES
# ==============================================================================

variable "project_name" {
  description = "Project name"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "repository_name" {
  description = "Name of the ECR repository (will be prefixed with project-environment)"
  type        = string
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# ==============================================================================
# ECR CONFIGURATION
# ==============================================================================

variable "image_tag_mutability" {
  description = "The tag mutability setting for the repository (MUTABLE or IMMUTABLE)"
  type        = string
  default     = "MUTABLE"
  validation {
    condition     = contains(["MUTABLE", "IMMUTABLE"], var.image_tag_mutability)
    error_message = "image_tag_mutability must be either MUTABLE or IMMUTABLE"
  }
}

variable "scan_on_push" {
  description = "Enable image scanning on push"
  type        = bool
  default     = true
}

variable "encryption_type" {
  description = "Encryption type to use (AES256 or KMS)"
  type        = string
  default     = "AES256"
  validation {
    condition     = contains(["AES256", "KMS"], var.encryption_type)
    error_message = "encryption_type must be either AES256 or KMS"
  }
}

variable "kms_key_arn" {
  description = "ARN of KMS key to use for encryption (required if encryption_type is KMS)"
  type        = string
  default     = null
}

# ==============================================================================
# LIFECYCLE POLICY
# ==============================================================================

variable "lifecycle_policy" {
  description = "Custom lifecycle policy JSON. If not provided, a default policy will be used"
  type        = string
  default     = null
}

variable "enable_default_lifecycle_policy" {
  description = "Enable default lifecycle policy if no custom policy is provided"
  type        = bool
  default     = true
}

variable "max_image_count" {
  description = "Maximum number of tagged images to keep (used in default lifecycle policy)"
  type        = number
  default     = 10
}

variable "untagged_image_expiration_days" {
  description = "Number of days to keep untagged images (used in default lifecycle policy)"
  type        = number
  default     = 7
}

# ==============================================================================
# REPOSITORY POLICY
# ==============================================================================

variable "repository_policy" {
  description = "Custom repository policy JSON (for cross-account access, etc.)"
  type        = string
  default     = null
}

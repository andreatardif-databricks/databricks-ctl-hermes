# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "instance_profile_arn" {
  type        = string
  description = "ARN of the IAM instance profile to register with Databricks"

  validation {
    condition     = can(regex("^arn:aws:iam::[0-9]{12}:instance-profile/", var.instance_profile_arn))
    error_message = "instance_profile_arn must be a valid IAM instance profile ARN."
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

variable "group_ids" {
  type        = list(string)
  description = "List of Databricks group IDs to grant CAN_USE access to the instance profile"
  default     = []
}

variable "service_principal_ids" {
  type        = list(string)
  description = "List of Databricks service principal IDs to grant CAN_USE access to the instance profile"
  default     = []
}

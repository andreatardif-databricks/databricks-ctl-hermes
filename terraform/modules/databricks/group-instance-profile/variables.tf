# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "group_id" {
  type        = string
  description = "The ID of the Databricks group"
}

variable "instance_profile_id" {
  type        = string
  description = "The ARN of the instance profile to attach to the group"
}

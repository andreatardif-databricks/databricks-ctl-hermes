variable "workspace_url" {
  description = "Databricks workspace URL. Referenced in the token comment to establish an implicit graph dependency on the workspace resource."
  type        = string
}

variable "comment" {
  description = "Comment attached to the Databricks token."
  type        = string
  default     = "Terraform workspace automation token"
}

variable "rotation_days" {
  description = "Number of days between token rotations."
  type        = number
  default     = 30
}

variable "lifetime_days" {
  description = "Token lifetime in days. Should exceed rotation_days to allow a safety buffer for delayed applies."
  type        = number
  default     = 35
}

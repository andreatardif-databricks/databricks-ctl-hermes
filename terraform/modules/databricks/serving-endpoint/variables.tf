# ==============================================================================
# DATABRICKS SERVING ENDPOINT MODULE VARIABLES
# ==============================================================================

variable "endpoint_names" {
  description = "List of serving endpoint names to grant permissions on"
  type        = list(string)

  validation {
    condition     = length(var.endpoint_names) > 0
    error_message = "At least one endpoint name must be provided."
  }
}

variable "permission_level" {
  description = "Permission level to grant. Valid values: CAN_VIEW, CAN_QUERY, CAN_MANAGE"
  type        = string
  default     = "CAN_QUERY"

  validation {
    condition     = contains(["CAN_VIEW", "CAN_QUERY", "CAN_MANAGE"], var.permission_level)
    error_message = "Permission level must be one of: CAN_VIEW, CAN_QUERY, CAN_MANAGE."
  }
}

variable "service_principal_id" {
  description = "Application ID of the service principal to grant access to. Mutually exclusive with group_name and user_name."
  type        = string
  default     = null
}

variable "group_name" {
  description = "Name of the group to grant access to. Mutually exclusive with service_principal_id and user_name."
  type        = string
  default     = null
}

variable "user_name" {
  description = "Email of the user to grant access to. Mutually exclusive with service_principal_id and group_name."
  type        = string
  default     = null
}

variable "additional_access_controls" {
  description = <<-EOT
    Additional access controls to apply to endpoints alongside the primary principal.
    Useful for preserving existing group permissions while adding service principals.
    
    Example:
    [
      {
        group_name = "data-science-team"
        permission_level = "CAN_MANAGE"
      }
    ]
  EOT
  type = list(object({
    service_principal_id = optional(string)
    group_name           = optional(string)
    user_name            = optional(string)
    permission_level     = string
  }))
  default = []
}

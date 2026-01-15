# ==============================================================================
# SSM PARAMETERS MODULE - INPUT VARIABLES
# ==============================================================================

variable "ssm_parameters" {
  description = "List of SSM parameters organized by service"
  type = list(object({
    service_name = string
    custom_tags  = optional(map(string), {})
    parameters = list(object({
      name        = string
      description = string
      type        = optional(string, "String")
      value       = string
    }))
  }))
  default = []
}

variable "workspace_name" {
  description = "Full workspace name used in parameter path (e.g., ctl-dev-us-east-1)"
  type        = string
}

variable "workspace" {
  description = "Short workspace identifier (e.g., ctl-dev)"
  type        = string
}

variable "environment" {
  description = "Environment (e.g., dev, stg, prod)"
  type        = string
}

variable "customer" {
  description = "Customer identifier (e.g., ctl)"
  type        = string
}

variable "custom_tags" {
  description = "Additional tags to apply to all parameters"
  type        = map(string)
  default     = {}
}

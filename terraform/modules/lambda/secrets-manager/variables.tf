# ==============================================================================
# SECRETS MANAGER MODULE - INPUT VARIABLES
# ==============================================================================

variable "secrets" {
  description = "List of secrets organized by service"
  type = list(object({
    service_name = string
    custom_tags  = optional(map(string), {})
    parameters = list(object({
      name          = string
      description   = string
      secret_string = string
    }))
  }))
  default   = []
  sensitive = true
}

variable "workspace_name" {
  description = "Full workspace name used in secret path (e.g., ctl-dev-us-east-1)"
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
  description = "Additional tags to apply to all secrets"
  type        = map(string)
  default     = {}
}

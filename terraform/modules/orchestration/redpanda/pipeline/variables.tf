variable "cluster_api_url" {
  description = "The cluster API URL"
  type        = string
}

variable "display_name" {
  description = "User-friendly display name for the pipeline"
  type        = string
}

variable "description" {
  description = "Optional description of the pipeline"
  type        = string
  default     = null
}

variable "config_yaml" {
  description = "The Redpanda Connect pipeline configuration in YAML format"
  type        = string
  sensitive   = true
}

variable "state" {
  description = "Desired state of the pipeline: 'running' or 'stopped'"
  type        = string
  default     = "stopped"

  validation {
    condition     = contains(["running", "stopped"], var.state)
    error_message = "State must be either 'running' or 'stopped'."
  }
}

variable "allow_deletion" {
  description = "Allows deletion of the pipeline. Must be set to true to delete the resource."
  type        = bool
  default     = false
}

variable "resources" {
  description = "Resource allocation for the pipeline"
  type = object({
    memory_shares = optional(string)
    cpu_shares    = optional(string)
  })
  default = null
}

variable "tags" {
  description = "Key-value pairs to tag the pipeline for organization and filtering"
  type        = map(string)
  default     = {}
}

variable "timeouts" {
  description = "Timeout configuration for pipeline operations"
  type = object({
    create = optional(string, "30m")
    update = optional(string, "30m")
    delete = optional(string, "30m")
  })
  default = null
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}

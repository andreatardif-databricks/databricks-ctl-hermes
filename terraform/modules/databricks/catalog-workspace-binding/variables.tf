# ==============================================================================
# DATABRICKS CATALOG WORKSPACE BINDING MODULE VARIABLES
# ==============================================================================

variable "catalog_name" {
  description = "Name of the catalog to bind to the workspace"
  type        = string
}

variable "workspace_id" {
  description = "Databricks workspace ID to bind the catalog to"
  type        = string
}

variable "binding_type" {
  description = "Type of binding: BINDING_TYPE_READ_WRITE or BINDING_TYPE_READ_ONLY"
  type        = string
  default     = "BINDING_TYPE_READ_WRITE"

  validation {
    condition     = contains(["BINDING_TYPE_READ_WRITE", "BINDING_TYPE_READ_ONLY"], var.binding_type)
    error_message = "binding_type must be either BINDING_TYPE_READ_WRITE or BINDING_TYPE_READ_ONLY"
  }
}

variable "depends_on_resources" {
  description = "Optional list of resources this binding depends on"
  type        = list(any)
  default     = []
}

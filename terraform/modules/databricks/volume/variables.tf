# ==============================================================================
# DATABRICKS VOLUME MODULE VARIABLES
# ==============================================================================

variable "volumes" {
  description = "Map of volumes to create"
  type = map(object({
    catalog_name     = string
    schema_name      = string
    volume_name      = string
    volume_type      = string
    comment          = optional(string, "Managed by Terraform")
    storage_location = optional(string, null)
  }))
  default = {}

  validation {
    condition = alltrue([
      for k, v in var.volumes : contains(["MANAGED", "EXTERNAL"], v.volume_type)
    ])
    error_message = "volume_type must be either 'MANAGED' or 'EXTERNAL'"
  }

  validation {
    condition = alltrue([
      for k, v in var.volumes : v.volume_type != "EXTERNAL" || v.storage_location != null
    ])
    error_message = "storage_location is required for EXTERNAL volumes"
  }
}

# ==============================================================================
# ROLE-BASED PERMISSION VARIABLES
# ==============================================================================

variable "permission_roles" {
  description = "Reusable permission role definitions with volume privileges"
  type        = map(list(string))
  default = {
    admin      = ["READ_VOLUME", "WRITE_VOLUME"]
    read_write = ["READ_VOLUME", "WRITE_VOLUME"]
    read_only  = ["READ_VOLUME"]
  }
}

variable "principals" {
  description = "Map of principal keys to their resolved IDs (e.g., 'sp:github-actions' = 'abc-123-def')"
  type        = map(string)
  default     = {}
}

variable "volume_permissions" {
  description = "Permission matrix: volume_full_name (catalog.schema.volume) -> principal_key -> role_name"
  type        = map(map(string))
  default     = {}
  # Example:
  # {
  #   "ctl_dev_silver.chimeradb.external_libraries" = {
  #     "sp:github-actions" = "read_write"
  #     "group:data_eng"    = "admin"
  #   }
  # }
}

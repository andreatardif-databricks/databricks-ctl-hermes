# ==============================================================================
# DATABRICKS SCHEMA MODULE VARIABLES
# ==============================================================================

variable "metastore_id" {
  description = "Databricks metastore ID"
  type        = string
}

variable "schemas" {
  description = "Map of schemas to create"
  type = map(object({
    catalog_name = string
    schema_name  = string
    comment      = optional(string, "Managed by Terraform")
  }))
  default = {}
}

# ==============================================================================
# ROLE-BASED PERMISSION VARIABLES
# ==============================================================================

variable "permission_roles" {
  description = "Reusable permission role definitions with schema privileges"
  type        = map(list(string))
  default = {
    admin           = ["ALL_PRIVILEGES"]
    read_write      = ["USE_SCHEMA", "SELECT", "MODIFY", "CREATE"]
    read_only       = ["USE_SCHEMA", "SELECT"]
    etl             = ["USE_SCHEMA", "SELECT", "MODIFY", "CREATE", "EXECUTE"]
    use_schema_only = ["USE_SCHEMA"]
  }
}

variable "principals" {
  description = "Map of principal keys to their resolved IDs (e.g., 'sp:github-actions' = 'abc-123-def')"
  type        = map(string)
  default     = {}
}

variable "schema_permissions" {
  description = "Permission matrix: schema_full_name -> principal_key -> role_name"
  type        = map(map(string))
  default     = {}
  # Example:
  # {
  #   "ctl_dev_raw.chimera" = {
  #     "sp:github-actions" = "admin"
  #     "group:data_eng"    = "read_write"
  #     "group:analysts"    = "read_only"
  #   }
  # }
}

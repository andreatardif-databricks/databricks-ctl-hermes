# ==============================================================================
# DATABRICKS CATALOG MODULE VARIABLES
# ==============================================================================

variable "metastore_id" {
  description = "Databricks metastore ID"
  type        = string
}

variable "workspace_id" {
  description = "Databricks workspace ID for catalog binding"
  type        = string
}

variable "workspace_name" {
  description = "Workspace name (used for catalog naming prefix)"
  type        = string
}

variable "catalogs" {
  description = "Map of catalogs to create"
  type = map(object({
    comment       = optional(string, "Managed by Terraform")
    force_destroy = optional(bool, false)
  }))
  default = {}
}

# ==============================================================================
# ROLE-BASED PERMISSION VARIABLES
# ==============================================================================

variable "permission_roles" {
  description = "Reusable permission role definitions with catalog privileges"
  type        = map(list(string))
  default = {
    admin            = ["ALL_PRIVILEGES"]
    read_write       = ["USE_CATALOG", "USE_SCHEMA", "SELECT", "MODIFY", "CREATE"]
    read_only        = ["USE_CATALOG", "USE_SCHEMA", "SELECT"]
    etl              = ["USE_CATALOG", "USE_SCHEMA", "SELECT", "MODIFY", "CREATE", "EXECUTE"]
    use_catalog_only = ["USE_CATALOG"]
  }
}

variable "principals" {
  description = "Map of principal keys to their resolved IDs (e.g., 'sp:github-actions' = 'abc-123-def')"
  type        = map(string)
  default     = {}
}

variable "catalog_permissions" {
  description = "Permission matrix: catalog_name -> principal_key -> role_name"
  type        = map(map(string))
  default     = {}
  # Example:
  # {
  #   "ctl_dev_raw" = {
  #     "sp:github-actions" = "admin"
  #     "group:data_eng"    = "admin"
  #     "group:analysts"    = "read_only"
  #   }
  # }
}

variable "external_catalog_permissions" {
  description = "Permission matrix for external catalogs (not created by this module): catalog_full_name -> principal_key -> role_name"
  type        = map(map(string))
  default     = {}
  # Example:
  # {
  #   "ctl_dev_transformation" = {
  #     "group:external-contractors-v4c" = "use_catalog_only"
  #   }
  # }
}

variable "workspace_name_prefix" {
  description = "Optional workspace name prefix override. If not provided, uses workspace_name."
  type        = string
  default     = ""
}

# ==============================================================================
# WORKSPACE CATALOGS MODULE
# ==============================================================================
# Creates Databricks catalogs, schemas, and manages permissions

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
    schemas = optional(list(object({
      name    = string
      comment = optional(string, "Managed by Terraform")
    })), [])
  }))
  default = {}
}

variable "service_principal_grants" {
  description = "List of service principals and their catalog/schema grants"
  type = list(object({
    service_principal_application_id = string
    catalog_grants = optional(list(object({
      catalog_name = string
      privileges   = list(string)
    })), [])
    schema_grants = optional(list(object({
      catalog_name = string
      schema_name  = string
      privileges   = list(string)
    })), [])
  }))
  default = []
}

variable "group_grants" {
  description = "List of groups and their catalog/schema grants"
  type = list(object({
    group_principal_id = string
    catalog_grants = optional(list(object({
      catalog_name = string
      privileges   = list(string)
    })), [])
    schema_grants = optional(list(object({
      catalog_name = string
      schema_name  = string
      privileges   = list(string)
    })), [])
  }))
  default = []
}

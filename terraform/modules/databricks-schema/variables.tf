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

variable "service_principal_grants" {
  description = "List of service principals and their schema grants"
  type = list(object({
    service_principal_application_id = string
    schema_grants = optional(list(object({
      catalog_name = string
      schema_name  = string
      privileges   = list(string)
    })), [])
  }))
  default = []
}

variable "group_grants" {
  description = "List of groups and their schema grants"
  type = list(object({
    group_principal_id = string
    schema_grants = optional(list(object({
      catalog_name = string
      schema_name  = string
      privileges   = list(string)
    })), [])
  }))
  default = []
}

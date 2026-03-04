# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "name" {
  type        = string
  description = "Name of the Unity Catalog connection (must be unique within metastore)"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]*$", var.name))
    error_message = "Connection name must start with lowercase letter or digit, and contain only lowercase letters, digits, hyphens, and underscores."
  }
}

variable "host" {
  type        = string
  description = "Database host endpoint (e.g., db.xxxxx.us-east-1.rds.amazonaws.com). When null, no connection resource is created and the module manages grants only for an existing connection identified by var.name."
  default     = null
}

variable "user" {
  type        = string
  description = "Database username for the connection. Required when host is set."
  default     = null
}

variable "password" {
  type        = string
  description = "Database password for the connection. Required when host is set."
  sensitive   = true
  default     = null
}

# ==============================================================================
# OPTIONAL VARIABLES
# ==============================================================================

variable "connection_type" {
  type        = string
  description = "Type of database connection"
  default     = "POSTGRESQL"

  validation {
    condition     = contains(["POSTGRESQL", "MYSQL", "SNOWFLAKE", "REDSHIFT", "SQLDW", "SQLSERVER", "DATABRICKS"], var.connection_type)
    error_message = "Connection type must be one of: POSTGRESQL, MYSQL, SNOWFLAKE, REDSHIFT, SQLDW, SQLSERVER, DATABRICKS."
  }
}

variable "port" {
  type        = number
  description = "Database port"
  default     = 5432
}

variable "comment" {
  type        = string
  description = "Description of the connection"
  default     = ""
}

variable "owner" {
  type        = string
  description = "Owner of the connection (group name or service principal display name)"
  default     = null
}

variable "properties" {
  type        = map(string)
  description = <<-EOT
    Additional properties/metadata for the connection.

    Example:
    {
      purpose     = "lakeflow-connect-cdc"
      environment = "dev"
      source_db   = "chimera"
      managed_by  = "terraform"
    }
  EOT
  default     = {}
}

variable "grants_list" {
  type = list(object({
    principal  = string
    privileges = list(string)
  }))
  description = <<-EOT
    Ordered list of grant entries with principal and privileges.
    Prefer this over a map when principal identifiers are apply-time values
    (for example, service principal application IDs from resources created in
    the same plan), because list length is known at plan time.

    Valid privileges: USE_CONNECTION, MANAGE, ALL_PRIVILEGES.

    Example:
    grants_list = [
      { principal = "data-eng-group",       privileges = ["USE_CONNECTION"] },
      { principal = "some-sp-app-id",       privileges = ["USE_CONNECTION"] },
    ]
  EOT
  default     = null
}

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
  description = "Database host endpoint (e.g., db.xxxxx.us-east-1.rds.amazonaws.com)"
}

variable "user" {
  type        = string
  description = "Database username for the connection"
}

variable "password" {
  type        = string
  description = "Database password for the connection"
  sensitive   = true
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

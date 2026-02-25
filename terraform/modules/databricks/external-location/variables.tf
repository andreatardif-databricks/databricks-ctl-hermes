# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "name" {
  type        = string
  description = "Name of the external location (must be unique within metastore)"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]*$", var.name))
    error_message = "External location name must start with lowercase letter or digit, and contain only lowercase letters, digits, hyphens, and underscores."
  }
}

variable "url" {
  type        = string
  description = "Cloud storage URL (e.g., s3://bucket-name/path/)"

  validation {
    condition     = can(regex("^(s3://|abfss://|gs://|wasbs://)", var.url))
    error_message = "URL must start with a valid cloud storage scheme (s3://, abfss://, gs://, or wasbs://)."
  }

  validation {
    condition     = endswith(var.url, "/")
    error_message = "URL must end with a trailing slash (/)."
  }
}

variable "credential_name" {
  type        = string
  description = "Name of the storage credential to use for authentication"
}

variable "owner" {
  type        = string
  description = "Owner of the external location (group name or service principal display name)"
}

# ==============================================================================
# OPTIONAL VARIABLES
# ==============================================================================

variable "comment" {
  type        = string
  description = "Description of the external location"
  default     = ""
}

variable "force_destroy" {
  type        = bool
  description = "Whether to allow deletion of the external location even if it's in use"
  default     = false
}

variable "read_only" {
  type        = bool
  description = "Whether the external location is read-only"
  default     = false
}

variable "skip_validation" {
  type        = bool
  description = "Whether to skip validation of the external location (useful during initial setup)"
  default     = false
}

variable "grants" {
  type        = map(list(string))
  description = <<-EOT
    Map of principal names to list of privileges to grant on the external location.
    
    Valid privileges:
    - READ_FILES: Allow reading files from this location
    - WRITE_FILES: Allow writing files to this location
    - BROWSE: Allow listing contents of this location
    - CREATE_MANAGED_STORAGE: Allow creating managed storage at this location
    - CREATE_EXTERNAL_TABLE: Allow creating external tables at this location
    - CREATE_EXTERNAL_VOLUME: Allow creating external volumes at this location
    - ALL_PRIVILEGES: Grant all privileges
    
    Example:
    {
      "data-eng-group" = ["READ_FILES", "BROWSE"]
      "analytics-group" = ["READ_FILES", "BROWSE"]
      "etl-service-principal" = ["READ_FILES", "WRITE_FILES", "BROWSE"]
    }
  EOT
  default     = {}

  validation {
    condition = alltrue([
      for principal, privileges in var.grants : alltrue([
        for privilege in privileges :
        contains([
          "READ_FILES",
          "WRITE_FILES",
          "BROWSE",
          "CREATE_MANAGED_STORAGE",
          "CREATE_EXTERNAL_TABLE",
          "CREATE_EXTERNAL_VOLUME",
          "ALL_PRIVILEGES"
        ], privilege)
      ])
    ])
    error_message = "Invalid privilege. Valid values are: READ_FILES, WRITE_FILES, BROWSE, CREATE_MANAGED_STORAGE, CREATE_EXTERNAL_TABLE, CREATE_EXTERNAL_VOLUME, ALL_PRIVILEGES."
  }
}

variable "grants_list" {
  type = list(object({
    principal  = string
    privileges = list(string)
  }))
  description = <<-EOT
    Ordered list of grant entries with principal and privileges.
    Prefer this over `grants` when principal identifiers are apply-time values
    (for example, service principal application IDs from resources created in
    the same plan), because list length is known at plan time.
  EOT
  default     = null
}

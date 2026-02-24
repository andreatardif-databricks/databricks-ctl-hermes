# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "name" {
  type        = string
  description = "Name of the storage credential (must be unique within metastore)"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]*$", var.name))
    error_message = "Storage credential name must start with lowercase letter or digit, and contain only lowercase letters, digits, hyphens, and underscores."
  }
}

variable "role_arn" {
  type        = string
  description = "ARN of the IAM role that Unity Catalog will assume"

  validation {
    condition     = can(regex("^arn:aws:iam::[0-9]{12}:role/", var.role_arn))
    error_message = "role_arn must be a valid AWS IAM role ARN."
  }
}

variable "owner" {
  type        = string
  description = "Owner of the storage credential (group name or service principal display name)"
}

# ==============================================================================
# OPTIONAL VARIABLES
# ==============================================================================

variable "comment" {
  type        = string
  description = "Description of the storage credential"
  default     = ""
}

variable "force_destroy" {
  type        = bool
  description = "Whether to allow deletion of the storage credential even if it's in use"
  default     = false
}

variable "grants" {
  type        = map(list(string))
  description = <<-EOT
    Map of principal names to list of privileges to grant on the storage credential.
    
    Valid privileges:
    - CREATE_EXTERNAL_LOCATION: Allow creating external locations using this credential
    - READ_FILES: Allow reading files through this credential
    - WRITE_FILES: Allow writing files through this credential
    - ALL_PRIVILEGES: Grant all privileges
    
    Example:
    {
      "data-eng-group" = ["CREATE_EXTERNAL_LOCATION"]
      "github-actions-sp" = ["READ_FILES"]
    }
  EOT
  default     = {}

  validation {
    condition = alltrue([
      for principal, privileges in var.grants : alltrue([
        for privilege in privileges :
        contains(["CREATE_EXTERNAL_LOCATION", "READ_FILES", "WRITE_FILES", "ALL_PRIVILEGES"], privilege)
      ])
    ])
    error_message = "Invalid privilege. Valid values are: CREATE_EXTERNAL_LOCATION, READ_FILES, WRITE_FILES, ALL_PRIVILEGES."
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

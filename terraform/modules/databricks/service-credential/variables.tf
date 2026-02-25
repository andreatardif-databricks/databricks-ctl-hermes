# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "name" {
  type        = string
  description = "Name of the service credential (must be unique within metastore)"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]*$", var.name))
    error_message = "Service credential name must start with lowercase letter or digit, and contain only lowercase letters, digits, hyphens, and underscores."
  }
}

variable "role_arn" {
  type        = string
  description = "ARN of the IAM role that Unity Catalog will assume for accessing AWS services"

  validation {
    condition     = can(regex("^arn:aws:iam::[0-9]{12}:role/", var.role_arn))
    error_message = "role_arn must be a valid AWS IAM role ARN."
  }
}

variable "owner" {
  type        = string
  description = "Owner of the service credential (group name or service principal display name)"
}

# ==============================================================================
# OPTIONAL VARIABLES
# ==============================================================================

variable "comment" {
  type        = string
  description = "Description of the service credential"
  default     = ""
}

variable "force_destroy" {
  type        = bool
  description = "Whether to allow deletion of the service credential even if it's in use"
  default     = false
}

variable "grants" {
  type        = map(list(string))
  description = <<-EOT
    Map of principal names to list of privileges to grant on the service credential.
    
    Valid privilege for service credentials:
    - ACCESS: Allow using this service credential to access AWS services
    
    Example:
    {
      "data-eng-group" = ["ACCESS"]
      "github-actions-sp" = ["ACCESS"]
    }
  EOT
  default     = {}

  validation {
    condition = alltrue([
      for principal, privileges in var.grants : alltrue([
        for privilege in privileges :
        contains(["ACCESS"], privilege)
      ])
    ])
    error_message = "Invalid privilege. The only valid value for service credentials is: ACCESS."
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

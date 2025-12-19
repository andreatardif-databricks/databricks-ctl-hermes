# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "scope_name" {
  description = "Name of the Databricks secret scope"
  type        = string
}

variable "secrets" {
  description = "Map of secret key names to their values. The databricks_secret resource handles value sensitivity automatically."
  type        = map(string)
  default     = {}
}

# ==============================================================================
# OPTIONAL VARIABLES
# ==============================================================================

variable "acls" {
  description = <<-EOF
    Map of principal names to their permission level for this secret scope.
    Principal can be a user email, group name, or service principal application ID.
    Permission must be one of: READ, WRITE, MANAGE.
  EOF
  type        = map(string)
  default     = {}

  validation {
    condition = alltrue([
      for permission in values(var.acls) : contains(["READ", "WRITE", "MANAGE"], permission)
    ])
    error_message = "ACL permission must be one of: READ, WRITE, MANAGE."
  }
}

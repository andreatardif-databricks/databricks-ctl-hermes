variable "cluster_id" {
  description = "The ID of the cluster where the Schema Registry ACL will be created"
  type        = string
}

variable "principal" {
  description = "The principal to apply this ACL for (e.g., User:alice or RedpandaRole:admin)"
  type        = string
}

variable "resource_type" {
  description = "The type of the resource (SUBJECT or REGISTRY)"
  type        = string

  validation {
    condition     = contains(["SUBJECT", "REGISTRY"], var.resource_type)
    error_message = "Resource type must be either SUBJECT or REGISTRY."
  }
}

variable "resource_name" {
  description = "The name of the resource this ACL entry will be on. Use '*' for wildcard."
  type        = string
}

variable "pattern_type" {
  description = "The pattern type of the resource (LITERAL or PREFIXED)"
  type        = string

  validation {
    condition     = contains(["LITERAL", "PREFIXED"], var.pattern_type)
    error_message = "Pattern type must be either LITERAL or PREFIXED."
  }
}

variable "host" {
  description = "The host address to use for this ACL. Use '*' for wildcard."
  type        = string
  default     = "*"
}

variable "operation" {
  description = "The operation type (ALL, READ, WRITE, DELETE, DESCRIBE, DESCRIBE_CONFIGS, ALTER, ALTER_CONFIGS)"
  type        = string

  validation {
    condition = contains([
      "ALL", "READ", "WRITE", "DELETE", "DESCRIBE",
      "DESCRIBE_CONFIGS", "ALTER", "ALTER_CONFIGS"
    ], var.operation)
    error_message = "Invalid operation type."
  }
}

variable "permission" {
  description = "The permission type (ALLOW or DENY)"
  type        = string

  validation {
    condition     = contains(["ALLOW", "DENY"], var.permission)
    error_message = "Permission must be either ALLOW or DENY."
  }
}

variable "username" {
  description = "Username for authentication"
  type        = string
  sensitive   = true
}

variable "password" {
  description = "Password for authentication"
  type        = string
  sensitive   = true
}

variable "allow_deletion" {
  description = "When set to true, allows the resource to be removed from state even if deletion fails"
  type        = bool
  default     = false
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}

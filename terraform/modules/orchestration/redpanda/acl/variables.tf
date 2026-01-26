variable "resource_type" {
  description = "The type of the resource (TOPIC, GROUP, CLUSTER, TRANSACTIONAL_ID, DELEGATION_TOKEN)"
  type        = string

  validation {
    condition = contains([
      "TOPIC",
      "GROUP",
      "CLUSTER",
      "TRANSACTIONAL_ID",
      "DELEGATION_TOKEN"
    ], var.resource_type)
    error_message = "Resource type must be one of: TOPIC, GROUP, CLUSTER, TRANSACTIONAL_ID, DELEGATION_TOKEN."
  }
}

variable "resource_name" {
  description = "The name of the resource this ACL entry will be on"
  type        = string
}

variable "resource_pattern_type" {
  description = "The pattern type of the resource (LITERAL, MATCH, PREFIXED)"
  type        = string

  validation {
    condition     = contains(["LITERAL", "MATCH", "PREFIXED"], var.resource_pattern_type)
    error_message = "Resource pattern type must be one of: LITERAL, MATCH, PREFIXED."
  }
}

variable "principal" {
  description = "The principal to apply this ACL for (e.g., User:username)"
  type        = string
}

variable "host" {
  description = "The host address to use for this ACL (use '*' for all hosts)"
  type        = string
  default     = "*"
}

variable "operation" {
  description = "The operation type (READ, WRITE, CREATE, DELETE, ALTER, DESCRIBE, CLUSTER_ACTION, DESCRIBE_CONFIGS, ALTER_CONFIGS, IDEMPOTENT_WRITE, ALL)"
  type        = string

  validation {
    condition = contains([
      "READ", "WRITE", "CREATE", "DELETE", "ALTER", "DESCRIBE",
      "CLUSTER_ACTION", "DESCRIBE_CONFIGS", "ALTER_CONFIGS",
      "IDEMPOTENT_WRITE", "ALL"
    ], var.operation)
    error_message = "Invalid operation type."
  }
}

variable "permission_type" {
  description = "The permission type (ALLOW or DENY)"
  type        = string

  validation {
    condition     = contains(["ALLOW", "DENY"], var.permission_type)
    error_message = "Permission type must be either ALLOW or DENY."
  }
}

variable "cluster_api_url" {
  description = "The cluster API URL"
  type        = string
}

variable "allow_deletion" {
  description = "When set to true, allows the resource to be removed from state even if the cluster is unreachable"
  type        = bool
  default     = false
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}

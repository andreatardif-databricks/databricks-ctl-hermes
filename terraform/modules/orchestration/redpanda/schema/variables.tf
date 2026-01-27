variable "cluster_id" {
  description = "The ID of the cluster where the schema is stored"
  type        = string
}

variable "subject" {
  description = "The subject name for the schema"
  type        = string
}

variable "schema_type" {
  description = "The type of schema (AVRO, JSON, PROTOBUF)"
  type        = string
  default     = "AVRO"

  validation {
    condition     = contains(["AVRO", "JSON", "PROTOBUF"], var.schema_type)
    error_message = "Schema type must be one of: AVRO, JSON, PROTOBUF."
  }
}

variable "schema" {
  description = "The schema definition in JSON format"
  type        = string
}

variable "username" {
  description = "The SASL username for Schema Registry authentication"
  type        = string
}

variable "password" {
  description = "The SASL password for Schema Registry authentication"
  type        = string
  sensitive   = true
}

variable "compatibility" {
  description = "The compatibility level for schema evolution (BACKWARD, BACKWARD_TRANSITIVE, FORWARD, FORWARD_TRANSITIVE, FULL, FULL_TRANSITIVE, NONE)"
  type        = string
  default     = "BACKWARD"

  validation {
    condition = contains([
      "BACKWARD", "BACKWARD_TRANSITIVE",
      "FORWARD", "FORWARD_TRANSITIVE",
      "FULL", "FULL_TRANSITIVE", "NONE"
    ], var.compatibility)
    error_message = "Invalid compatibility level."
  }
}

variable "allow_deletion" {
  description = "When enabled, prevents the resource from being deleted if the cluster is unreachable"
  type        = bool
  default     = false
}

variable "references" {
  description = "List of schema references"
  type = list(object({
    name    = string
    subject = string
    version = number
  }))
  default = []
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}

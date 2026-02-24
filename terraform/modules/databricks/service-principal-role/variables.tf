# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "service_principal_id" {
  type        = string
  description = "The internal ID of the Databricks service principal"
}

variable "role" {
  type        = string
  description = "The role or instance profile ARN to attach to the service principal"
}

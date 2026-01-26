variable "name" {
  description = "Name of the user, must be unique"
  type        = string
}

variable "password" {
  description = "Password of the user. Should be stored in a secret manager."
  type        = string
  sensitive   = true
}

variable "mechanism" {
  description = "Authentication mechanism (scram-sha-256 or scram-sha-512)"
  type        = string
  default     = "scram-sha-256"

  validation {
    condition     = contains(["scram-sha-256", "scram-sha-512"], var.mechanism)
    error_message = "Mechanism must be either 'scram-sha-256' or 'scram-sha-512'."
  }
}

variable "cluster_api_url" {
  description = "The cluster API URL"
  type        = string
}

variable "allow_deletion" {
  description = "Allows deletion of the user. If false, the user cannot be deleted and the resource will be removed from state on destruction."
  type        = bool
  default     = false
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}

variable "name" {
  description = "Name of the role, must be unique. Cannot be changed once created."
  type        = string
}

variable "cluster_api_url" {
  description = "The cluster API URL"
  type        = string
}

variable "allow_deletion" {
  description = "Allows deletion of the role. If false, the role cannot be deleted and the resource will be removed from state on destruction."
  type        = bool
  default     = false
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}

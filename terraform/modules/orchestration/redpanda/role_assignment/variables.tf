variable "role_name" {
  description = "The name of the role to assign"
  type        = string
}

variable "principal" {
  description = "The principal to assign the role to. Specify just the username (e.g., 'john.doe')"
  type        = string
}

variable "cluster_api_url" {
  description = "The cluster API URL"
  type        = string
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}

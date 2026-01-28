variable "name" {
  description = "Name of the resource group. Changing the name results in resource replacement."
  type        = string

  validation {
    condition     = length(var.name) > 0 && length(var.name) <= 64
    error_message = "Resource group name must be between 1 and 64 characters."
  }
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}

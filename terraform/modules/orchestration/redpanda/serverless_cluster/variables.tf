variable "name" {
  description = "Name of the serverless cluster"
  type        = string
}

variable "resource_group_id" {
  description = "The ID of the Resource Group in which to create the serverless cluster"
  type        = string
}

variable "serverless_region" {
  description = "Redpanda specific region of the serverless cluster (e.g., pro-us-east-1)"
  type        = string
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}

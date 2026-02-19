variable "name" {
  description = "Name of the DynamoDB table"
  type        = string
}

variable "billing_mode" {
  description = "DynamoDB billing mode (PAY_PER_REQUEST or PROVISIONED)"
  type        = string
  default     = "PAY_PER_REQUEST"

  validation {
    condition     = contains(["PAY_PER_REQUEST", "PROVISIONED"], var.billing_mode)
    error_message = "billing_mode must be PAY_PER_REQUEST or PROVISIONED."
  }
}

variable "hash_key" {
  description = "Name of the attribute to use as the hash (partition) key"
  type        = string
}

variable "range_key" {
  description = "Name of the attribute to use as the range (sort) key. Leave null if not needed."
  type        = string
  default     = null
}

variable "attributes" {
  description = "List of attribute definitions. Each attribute used as hash_key or range_key must be defined here."
  type = list(object({
    name = string
    type = string # S (String), N (Number), B (Binary)
  }))
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "table_tags" {
  description = "Additional tags specific to this table"
  type        = map(string)
  default     = {}
}

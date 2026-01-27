variable "name" {
  description = "The name of the topic"
  type        = string
}

variable "cluster_api_url" {
  description = "The cluster API URL"
  type        = string
}

variable "partition_count" {
  description = "The number of partitions for the topic. Increases are supported; decreases will recreate the topic if allow_deletion is true."
  type        = number
  default     = 1

  validation {
    condition     = var.partition_count > 0
    error_message = "Partition count must be greater than 0."
  }
}

variable "replication_factor" {
  description = "The replication factor for the topic, defining how many copies of data are kept for fault tolerance."
  type        = number
  default     = 3

  validation {
    condition     = var.replication_factor > 0 && var.replication_factor <= 5
    error_message = "Replication factor must be between 1 and 5."
  }
}

variable "allow_deletion" {
  description = "Indicates whether the topic can be deleted"
  type        = bool
  default     = false
}

variable "configuration" {
  description = "A map of string key/value pairs of topic configurations"
  type        = map(string)
  default     = {}
}

variable "common_tags" {
  description = "Common tags to apply to resources (for documentation purposes)"
  type        = map(string)
  default     = {}
}

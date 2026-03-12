variable "name_prefix" {
  description = "Name prefix for all resources (e.g., hermes-platformdb-test)"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for the security group"
  type        = string
}

variable "subnet_ids" {
  description = "Subnet IDs for the DB subnet group"
  type        = list(string)
}

variable "parameter_group_family" {
  description = "Aurora parameter group family (e.g., aurora-mysql8.0)"
  type        = string
  default     = "aurora-mysql8.0"
}

variable "parameter_group_suffix" {
  description = "Suffix for the parameter group name (appended to name_prefix)"
  type        = string
  default     = "params"
}

variable "parameter_group_description" {
  description = "Description for the cluster parameter group"
  type        = string
  default     = "Aurora MySQL cluster parameter group"
}

variable "cluster_parameters" {
  description = "List of cluster parameters to set"
  type = list(object({
    name         = string
    value        = string
    apply_method = optional(string, "pending-reboot")
  }))
  default = []
}

variable "security_group_description" {
  description = "Description for the MySQL security group"
  type        = string
  default     = "Security group for Aurora MySQL"
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}

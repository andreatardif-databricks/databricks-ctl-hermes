# terraform/modules/lambda/chimera-query/variables.tf

variable "function_name" {
  description = "Name of the Lambda function"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where Lambda will run"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for Lambda (should have route to Chimera via TGW)"
  type        = list(string)
}

variable "security_group_ids" {
  description = "List of security group IDs for Lambda"
  type        = list(string)
  default     = []
}

variable "db_host" {
  description = "Chimera database hostname"
  type        = string
}

variable "db_port" {
  description = "Chimera database port"
  type        = number
  default     = 5432
}

variable "db_name" {
  description = "Chimera database name"
  type        = string
}

variable "db_user" {
  description = "Chimera database user"
  type        = string
}

variable "cross_account_role_arn" {
  description = "ARN of the cross-account role to assume for Chimera access"
  type        = string
}

variable "external_id" {
  description = "External ID for assuming the cross-account role"
  type        = string
}

variable "runtime" {
  description = "Lambda runtime version"
  type        = string
  default     = "python3.11"
}

variable "timeout" {
  description = "Lambda timeout in seconds"
  type        = number
  default     = 60
}

variable "memory_size" {
  description = "Lambda memory size in MB"
  type        = number
  default     = 256
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention period in days"
  type        = number
  default     = 7
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# terraform/accounts/prod/shared-infrastructure/monitoring/variables.tf

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "hermes"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    Environment = "prod"
    ManagedBy   = "terraform"
    Component   = "redpanda-monitoring"
  }
}

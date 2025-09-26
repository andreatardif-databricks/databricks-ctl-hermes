# terraform/accounts/modules/storage/variables.tf

variable "project_name" {
  description = "Project name"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}

variable "estuary_data_plane_user_arn" {
  description = "ARN of the Estuary data plane user"
  type        = string
}

variable "estuary_flow_user_arn" {
  description = "ARN of the Estuary flow user"
  type        = string
}

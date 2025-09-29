# terraform/accounts/modules/database/variables.tf

variable "chimera_account_id" {
  description = "AWS Account ID where the chimera database resides"
  type        = string
}

variable "chimera_environment" {
  description = "Environment name in chimera account"
  type        = string
  default     = "dev"
}

variable "database_name" {
  description = "Name of the database to connect to"
  type        = string
  default     = "chimera"
}

variable "database_user" {
  description = "Database user for read-only access"
  type        = string
  default     = "chimera_data_eng_ro"
}

variable "region" {
  description = "AWS region where the database resides"
  type        = string
  default     = "us-east-1"
}

variable "chimera_external_id" {
  description = "External ID for cross-account access"
  type        = string
  default     = "hermes-sandbox-chimera-access"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

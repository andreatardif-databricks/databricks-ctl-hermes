# terraform/accounts/data-sandbox/variables.tf
# Variables for Chimera Cross-Account Database Access Infrastructure

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "hermes"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "data-sandbox"
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Owner       = "data-eng-team"
    Purpose     = "chimera-database-access"
    CostCenter  = "engineering"
  }
}

# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS VARIABLES
# ==============================================================================

variable "chimera_account_id" {
  description = "AWS Account ID where the chimera database resides"
  type        = string
  default     = ""  # TODO: Replace with actual chimera account ID
}

variable "chimera_environment" {
  description = "Environment name in chimera account (e.g., 'dev', 'preprod')"
  type        = string
  default     = "dev"
}

variable "chimera_database_name" {
  description = "Name of the chimera database to connect to"
  type        = string
  default     = "chimera"
}

variable "chimera_database_user" {
  description = "Database user for read-only access to chimera"
  type        = string
  default     = "chimera_data_eng_ro"
}

variable "chimera_external_id" {
  description = "External ID for secure cross-account access to chimera database"
  type        = string
  default     = "hermes-sandbox-chimera-access"
}

variable "chimera_db_endpoint" {
  description = "Chimera database endpoint URL"
  type        = string
  default     = "shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
}
# terraform/infrastructure/data-sandbox/variables.tf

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

variable "estuary_account_id" {
  description = "Estuary's AWS account ID"
  type        = string
  #TODO get this from Estuary documentation or support
}

variable "estuary_external_id" {
  description = "External ID for Estuary cross-account access"
  type        = string
  #TODO get this from Estuary documentation or support
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Owner       = "data-eng-team"
    Purpose     = "estuary-integration"
    CostCenter  = "engineering"
  }
}
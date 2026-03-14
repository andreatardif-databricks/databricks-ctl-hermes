# terraform/accounts/data-sandbox/variables.tf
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
    Owner      = "data-eng-team"
    Purpose    = "hermes-data-sandbox"
    CostCenter = "engineering"
  }
}

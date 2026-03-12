# terraform/accounts/us-staging/shared-infrastructure/variables.tf

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "hermes"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "us-staging"
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.190.0.0/16"
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets (Databricks cluster networking)"
  type        = list(string)
  default     = ["10.190.0.0/19", "10.190.32.0/19", "10.190.64.0/19"]
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (NAT Gateway)"
  type        = list(string)
  default     = ["10.190.128.0/24", "10.190.129.0/24", "10.190.130.0/24"]
}

variable "databricks_account_id" {
  description = "Databricks account ID for External ID in Unity Catalog trust policies"
  type        = string
}

variable "first_run" {
  type        = bool
  description = "Set to true for initial creation (excludes self-assuming trust). Set to false after first apply to enable self-assuming trust policy (required by Unity Catalog)."
}

variable "service_credential_role_name" {
  description = "Name of the Unity Catalog service credential IAM role for ctl-stage Secrets Manager access"
  type        = string
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    Environment = "us-staging"
    ManagedBy   = "terraform"
    Component   = "shared-infrastructure"
  }
}

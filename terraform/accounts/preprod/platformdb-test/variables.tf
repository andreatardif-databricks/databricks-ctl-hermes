# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "hermes"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "preprod"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
}

# ==============================================================================
# VPC CONFIGURATION
# ==============================================================================

variable "vpc_cidr" {
  description = "CIDR block for the platformdb-test VPC"
  type        = string
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets (database subnets)"
  type        = list(string)
}

# ==============================================================================
# REDPANDA PEERING CONFIGURATION
# ==============================================================================

variable "redpanda_cidr_block" {
  description = "CIDR block of the Redpanda BYOC VPC"
  type        = string
}

# ==============================================================================
# RDS CONFIGURATION
# ==============================================================================

variable "snapshot_identifier" {
  description = "DB cluster snapshot identifier to restore from"
  type        = string
}

variable "rds_instance_class" {
  description = "Instance class for Aurora MySQL instances"
  type        = string
  default     = "db.t4g.medium"
}

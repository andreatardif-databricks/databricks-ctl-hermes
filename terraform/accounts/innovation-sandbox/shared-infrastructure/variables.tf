# terraform/accounts/innovation-sandbox/shared-infrastructure/variables.tf

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "hermes"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "innovation-sandbox"
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    Environment = "innovation-sandbox"
    ManagedBy   = "terraform"
    Component   = "shared-infrastructure"
  }
}

###############################################################################
# Networking
###############################################################################

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.32.0.0/16"
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets (one per AZ)"
  type        = list(string)
  default     = ["10.32.1.0/24", "10.32.2.0/24", "10.32.3.0/24"]
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (one per AZ)"
  type        = list(string)
  default     = ["10.32.101.0/24", "10.32.102.0/24", "10.32.103.0/24"]
}

###############################################################################
# EKS
###############################################################################

variable "eks_cluster_version" {
  description = "Kubernetes version for the EKS cluster"
  type        = string
  default     = "1.30"
}

variable "eks_public_access_cidrs" {
  description = "CIDR blocks allowed to reach the EKS public API endpoint. Restrict to office/CI IPs in practice."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

###############################################################################
# RDS PostgreSQL
###############################################################################

variable "postgres_engine_version" {
  description = "PostgreSQL engine version"
  type        = string
  default     = "16"
}

variable "rds_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.medium"
}

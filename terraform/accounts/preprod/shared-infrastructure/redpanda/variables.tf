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

# ==============================================================================
# AWS CONFIGURATION
# ==============================================================================

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

# ==============================================================================
# COMMON TAGS
# ==============================================================================

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    Environment = "preprod"
    ManagedBy   = "terraform"
    Component   = "redpanda-cdc"
  }
}

# ==============================================================================
# CHIMERA VPC PEERING CONFIGURATION
# ==============================================================================

variable "chimera_dev_vpc_id" {
  description = "VPC ID of the Chimera Dev environment (multiple VPCs may share CIDR 10.23.0.0/16)"
  type        = string
}

variable "chimera_dev_vpc_cidr" {
  description = "CIDR block of the Chimera Dev VPC"
  type        = string
}

variable "chimera_stage_vpc_id" {
  description = "VPC ID of the Chimera Stage environment"
  type        = string
}

variable "chimera_stage_vpc_cidr" {
  description = "CIDR block of the Chimera Stage VPC"
  type        = string
}

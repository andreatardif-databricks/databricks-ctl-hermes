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
  default     = "prod"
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
    Environment = "prod"
    ManagedBy   = "terraform"
    Component   = "redpanda-cdc"
  }
}

# ==============================================================================
# REDPANDA SHARED INFRASTRUCTURE VARIABLES
# ==============================================================================

# ------------------------------------------------------------------------------
# RESOURCE GROUP
# ------------------------------------------------------------------------------

variable "redpanda_resource_group_name" {
  description = "Redpanda resource group name"
  type        = string
  default     = "chimera-cdc-prod-rg"
}

# ------------------------------------------------------------------------------
# NETWORK
# ------------------------------------------------------------------------------

variable "redpanda_network_name" {
  description = "Redpanda network name"
  type        = string
  default     = "chimera-cdc-prod-network"
}

variable "redpanda_cidr_block" {
  description = "CIDR block for the Redpanda-managed VPC (standard BYOC mode). Must use 10.60-79.x.x/20 range per Network Address Assignments convention."
  type        = string
  default     = "10.62.0.0/20"

  validation {
    condition     = can(regex("^10\\.(6[0-9]|7[0-9])\\.\\d+\\.\\d+/20$", var.redpanda_cidr_block))
    error_message = "Redpanda CIDR must be a /20 in the 10.60-79.x.x range. See https://crisistextline.atlassian.net/wiki/spaces/ID/pages/2692546600"
  }
}

# ------------------------------------------------------------------------------
# CLUSTER
# ------------------------------------------------------------------------------

variable "redpanda_cluster_name" {
  description = "Redpanda cluster name"
  type        = string
  default     = "ctl-chimera-prod-cluster"
}

variable "redpanda_throughput_tier" {
  description = "Cluster throughput tier"
  type        = string
  default     = "tier-2-aws-v3-arm"

  validation {
    condition     = can(regex("^tier-[0-9]+-aws", var.redpanda_throughput_tier))
    error_message = "Throughput tier must be in format 'tier-X-aws-vX-xxx'"
  }
}

variable "redpanda_zones" {
  description = "List of availability zones"
  type        = list(string)
  default     = ["use1-az1", "use1-az2", "use1-az4"]

  validation {
    condition     = length(var.redpanda_zones) >= 1 && length(var.redpanda_zones) <= 3
    error_message = "Must provide 1-3 availability zones"
  }
}

variable "redpanda_version" {
  description = "Redpanda version"
  type        = string
  default     = "25.3"
}

variable "redpanda_allow_deletion" {
  description = "Whether to allow deletion of Redpanda resources"
  type        = bool
  default     = true
}

# ==============================================================================
# VPC PEERING - CHIMERA PROD
# ==============================================================================
# VPC IDs are explicitly required because multiple VPCs share the same CIDR blocks.
# Route tables are automatically discovered via tags (*private*, service=backend).

variable "chimera_prod_vpc_id" {
  description = "Chimera Prod VPC ID"
  type        = string
}

variable "chimera_prod_vpc_cidr" {
  description = "CIDR block for Chimera Prod VPC"
  type        = string
}

variable "chimera_prod_db_security_group_id" {
  description = "Security group ID for Chimera Prod RDS instances (shared-chimera-prod-backend-sg)"
  type        = string
}

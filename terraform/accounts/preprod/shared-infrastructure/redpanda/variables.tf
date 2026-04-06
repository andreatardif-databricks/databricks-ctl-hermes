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
# REDPANDA SHARED INFRASTRUCTURE VARIABLES
# ==============================================================================

# ------------------------------------------------------------------------------
# RESOURCE GROUP
# ------------------------------------------------------------------------------

variable "redpanda_resource_group_name" {
  description = "Redpanda resource group name"
  type        = string
  default     = "chimera-cdc-resource-group"
}

# ------------------------------------------------------------------------------
# NETWORK
# ------------------------------------------------------------------------------

variable "redpanda_network_name" {
  description = "Redpanda network name"
  type        = string
  default     = "private-network-ctl-chimera-preprod"
}

variable "redpanda_cidr_block" {
  description = "CIDR block for the Redpanda-managed VPC (standard BYOC mode). Must use 10.60-79.x.x/20 range per Network Address Assignments convention."
  type        = string
  default     = "10.60.0.0/20"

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
  default     = "ctl-chimera-preprod-shared"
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
  default     = false
}

# ==============================================================================
# VPC PEERING - CHIMERA
# ==============================================================================
# VPC IDs are explicitly required because multiple VPCs share the same CIDR blocks.
# Route tables are automatically discovered via tags (*private*, service=backend).

variable "chimera_dev_vpc_id" {
  description = "Chimera Dev VPC ID"
  type        = string
}

variable "chimera_dev_vpc_cidr" {
  description = "CIDR block for Chimera Dev VPC"
  type        = string
}

variable "chimera_stage_vpc_id" {
  description = "Chimera Stage VPC ID"
  type        = string
}

variable "chimera_stage_vpc_cidr" {
  description = "CIDR block for Chimera Stage VPC"
  type        = string
}

variable "chimera_dev_db_security_group_id" {
  description = "Security group ID for Chimera Dev RDS instances"
  type        = string
}

variable "chimera_stage_db_security_group_id" {
  description = "Security group ID for Chimera Stage RDS instances"
  type        = string
}

# ==============================================================================
# VPC PEERING - US-STAGING PLATFORM DB (CROSS-ACCOUNT)
# ==============================================================================

variable "us_staging_platformdb_vpc_id" {
  description = "VPC ID of the Platform DB VPC in us-staging account"
  type        = string
}

variable "us_staging_platformdb_vpc_cidr" {
  description = "CIDR block for the Platform DB VPC in us-staging"
  type        = string
  default     = "10.1.0.0/16"
}

variable "us_staging_account_id" {
  description = "AWS account ID for us-staging"
  type        = string
  default     = "092841053073"
}

# ==============================================================================
# VPC PEERING - US-PRIMARY PLATFORM DB (CROSS-ACCOUNT)
# ==============================================================================

variable "us_primary_platformdb_vpc_id" {
  description = "VPC ID of the Platform DB VPC in us-primary account"
  type        = string
}

variable "us_primary_platformdb_vpc_cidr" {
  description = "CIDR block for the Platform DB VPC in us-primary"
  type        = string
  default     = "10.0.0.0/16"
}

variable "us_primary_account_id" {
  description = "AWS account ID for us-primary"
  type        = string
  default     = "703136292488"
}

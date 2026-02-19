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
# ==============================================================================
# REDPANDA SHARED INFRASTRUCTURE VARIABLES
# ==============================================================================
# Variables for cluster, network, and VPC resources only
# Pipeline-specific variables are in dev/ and stage/ directories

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

variable "redpanda_dynamodb_table_arn" {
  description = "DynamoDB table ARN (required for BYOVPC mode)"
  type        = string
  default     = null
}

variable "redpanda_management_bucket_arn" {
  description = "Management S3 bucket ARN (required for BYOVPC mode)"
  type        = string
  default     = null
}

# ------------------------------------------------------------------------------
# CLUSTER
# ------------------------------------------------------------------------------

variable "redpanda_cluster_name" {
  description = "Redpanda cluster name (shared by dev and stage)"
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
  default     = "25.3.5"
}

variable "redpanda_allow_deletion" {
  description = "Whether to allow deletion of Redpanda resources"
  type        = bool
  default     = false
}

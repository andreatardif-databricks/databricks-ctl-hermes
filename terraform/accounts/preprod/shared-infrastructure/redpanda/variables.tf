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
# REDPANDA VPC CONFIGURATION
# ==============================================================================

variable "redpanda_use_existing_vpc" {
  description = <<-EOT
    Whether to use existing Redpanda VPC.
    - true: Use existing VPC (Dev environment, manually created)
    - false: Create new VPC (Stage/Prod environments, managed by Terraform)
  EOT
  type        = bool
  default     = true
}

variable "redpanda_existing_vpc_id" {
  description = <<-EOT
    Existing Redpanda VPC ID (used when redpanda_use_existing_vpc = true)
    Dev environment: vpc-0e8a897eeb7fd0142
  EOT
  type        = string
  default     = "vpc-0e8a897eeb7fd0142"
}

variable "redpanda_existing_subnet_ids" {
  description = <<-EOT
    Subnet IDs used by the existing Redpanda broker (required when redpanda_use_existing_vpc = true)
    Dev environment: Manually specify the subnets used by existing broker
  EOT
  type        = list(string)
  default     = []
}

variable "redpanda_existing_route_table_ids" {
  description = <<-EOT
    Route table IDs for adding VPC peering routes to Chimera (required when redpanda_use_existing_vpc = true)
    Dev environment: Manually specify all private subnet route tables
  EOT
  type        = list(string)
  default     = []
}

variable "redpanda_new_vpc_cidr" {
  description = <<-EOT
    New VPC CIDR range (used when redpanda_use_existing_vpc = false)
    Recommended allocation:
    - Stage: 10.60.0.0/16
    - Prod:  10.70.0.0/16
  EOT
  type        = string
  default     = "10.60.0.0/16"
}

variable "redpanda_new_vpc_name" {
  description = "New VPC name (used when redpanda_use_existing_vpc = false)"
  type        = string
  default     = "redpanda-cdc-vpc"
}

variable "redpanda_public_subnet_cidrs" {
  description = "Public subnet CIDRs for new VPC (used when redpanda_use_existing_vpc = false)"
  type        = list(string)
}

variable "redpanda_private_subnet_cidrs" {
  description = "Private subnet CIDRs for new VPC (used when redpanda_use_existing_vpc = false)"
  type        = list(string)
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

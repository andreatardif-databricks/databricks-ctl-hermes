# ==============================================================================
# REDPANDA VPC CONFIGURATION - Conditional Logic
# ==============================================================================
# This file supports two VPC configuration modes:
# 1. Use existing VPC (Dev environment) - Automatically queried via Data Source
# 2. Create new VPC (Stage/Prod environments) - Created via VPC Module
#
# Both modes provide unified locals interface for VPC ID, Subnet IDs, Route Table IDs
# ==============================================================================

# ------------------------------------------------------------------------------
# CONFIGURATION VARIABLES
# ------------------------------------------------------------------------------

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
    Subnet IDs to use for TGW attachment (required when redpanda_use_existing_vpc = true)
    Dev environment: Manually specify the subnets used by existing broker
  EOT
  type        = list(string)
  default     = []
}

variable "redpanda_existing_route_table_ids" {
  description = <<-EOT
    Route table IDs for adding Chimera routes (required when redpanda_use_existing_vpc = true)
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

# ------------------------------------------------------------------------------
# DATA SOURCES - Query Existing VPC Resources
# ------------------------------------------------------------------------------

# Query existing VPC information
data "aws_vpc" "redpanda_existing" {
  count = var.redpanda_use_existing_vpc ? 1 : 0
  id    = var.redpanda_existing_vpc_id
}

# Query Route Table associated with each Private Subnet
data "aws_route_table" "redpanda_existing_private" {
  for_each = var.redpanda_use_existing_vpc ? toset(var.redpanda_existing_subnet_ids) : []

  subnet_id = each.value
}

# ------------------------------------------------------------------------------
# VPC MODULE - Create New VPC
# ------------------------------------------------------------------------------

module "redpanda_new_vpc" {
  count  = var.redpanda_use_existing_vpc ? 0 : 1
  source = "../../../../modules/vpc"

  project_name = var.redpanda_new_vpc_name
  environment  = var.environment

  vpc_cidr = var.redpanda_new_vpc_cidr

  # Subnet CIDRs (must be within VPC CIDR range)
  public_subnet_cidrs  = var.redpanda_public_subnet_cidrs
  private_subnet_cidrs = var.redpanda_private_subnet_cidrs

  # Network Configuration
  enable_nat_gateway = true
  single_nat_gateway = false # One NAT Gateway per AZ (high availability)

  # VPC Endpoints (for private connection to AWS services)
  # Only enable endpoints required for Redpanda CDC pipeline
  # Other endpoints (ec2, ssm, sts, etc.) can use NAT Gateway if needed
  enable_vpc_endpoints = true
  vpc_endpoints = {
    s3             = true  # S3 Gateway Endpoint (free) - CDC data output
    secretsmanager = true  # Secrets Manager Interface Endpoint - Redpanda API credentials
    ec2            = false # Not needed - use NAT Gateway
    ssm            = false # Not needed - unless Session Manager debugging required
    ssmmessages    = false # Not needed - unless Session Manager debugging required
    ec2messages    = false # Not needed - unless Session Manager debugging required
    sts            = false # Not needed - using IAM User with access keys, not IAM Role
  }

  # Disable Estuary security group (not needed for Redpanda)
  create_estuary_security_group = false

  common_tags = merge(var.common_tags, {
    Component = "redpanda-cdc"
    Purpose   = "byoc-vpc"
    ManagedBy = "terraform"
  })
}

# ------------------------------------------------------------------------------
# UNIFIED LOCALS - Single Interface for Both Modes
# ------------------------------------------------------------------------------

locals {
  # VPC ID (from existing or new VPC)
  redpanda_vpc_id = var.redpanda_use_existing_vpc ? (
    var.redpanda_existing_vpc_id
    ) : (
    module.redpanda_new_vpc[0].vpc_id
  )

  # VPC CIDR (from existing or new VPC)
  redpanda_vpc_cidr = var.redpanda_use_existing_vpc ? (
    data.aws_vpc.redpanda_existing[0].cidr_block
    ) : (
    module.redpanda_new_vpc[0].vpc_cidr_block
  )

  # VPC ARN (for Redpanda Network Module)
  redpanda_vpc_arn = var.redpanda_use_existing_vpc ? (
    data.aws_vpc.redpanda_existing[0].arn
    ) : (
    module.redpanda_new_vpc[0].vpc_arn
  )

  # Private Subnet IDs (for Transit Gateway Attachment)
  redpanda_private_subnet_ids = var.redpanda_use_existing_vpc ? (
    var.redpanda_existing_subnet_ids
    ) : (
    module.redpanda_new_vpc[0].private_subnet_ids
  )

  # Private Subnet ARNs (for Redpanda Network Module BYOVPC)
  redpanda_private_subnet_arns = [
    for subnet_id in local.redpanda_private_subnet_ids :
    "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:subnet/${subnet_id}"
  ]

  # Route Table IDs (for Transit Gateway route configuration)
  redpanda_route_table_ids = var.redpanda_use_existing_vpc ? (
    var.redpanda_existing_route_table_ids
    ) : (
    module.redpanda_new_vpc[0].private_route_table_ids
  )

  # TGW Attachment Subnet IDs (one subnet per AZ)
  # For existing VPC: use all private subnets
  # For new VPC: use all private subnets
  redpanda_tgw_subnet_ids = local.redpanda_private_subnet_ids
}

# ------------------------------------------------------------------------------
# OUTPUTS - VPC Configuration Info
# ------------------------------------------------------------------------------

output "redpanda_vpc_config" {
  description = "Redpanda VPC configuration information"
  value = {
    mode               = var.redpanda_use_existing_vpc ? "existing" : "new"
    vpc_id             = local.redpanda_vpc_id
    vpc_cidr           = local.redpanda_vpc_cidr
    private_subnet_ids = local.redpanda_private_subnet_ids
    route_table_ids    = local.redpanda_route_table_ids
    tgw_subnet_ids     = local.redpanda_tgw_subnet_ids
    subnet_count       = length(local.redpanda_private_subnet_ids)
    route_table_count  = length(local.redpanda_route_table_ids)
  }
}

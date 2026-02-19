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

  # Private Subnet IDs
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

  # Route Table IDs (for VPC peering route configuration)
  redpanda_route_table_ids = var.redpanda_use_existing_vpc ? (
    var.redpanda_existing_route_table_ids
    ) : (
    module.redpanda_new_vpc[0].private_route_table_ids
  )
}

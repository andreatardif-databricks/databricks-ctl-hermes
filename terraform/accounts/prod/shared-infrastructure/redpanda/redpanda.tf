# ==============================================================================
# REDPANDA CLOUD INFRASTRUCTURE - PostgreSQL CDC to S3
# ==============================================================================
# Architecture: PostgreSQL (Chimera) → Redpanda Connect Pipeline → S3
# Authentication: PostgreSQL IAM Auth + AWS S3 IAM Role
# Mode: Standard BYOC (Redpanda manages VPC and AWS resources)
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. RESOURCE GROUP
# ------------------------------------------------------------------------------

module "redpanda_resource_group" {
  source = "../../../../modules/orchestration/redpanda/resource_group"

  name = var.redpanda_resource_group_name

  common_tags = merge(var.common_tags, {
    Component = "redpanda"
    Purpose   = "chimera-cdc"
  })
}

# ------------------------------------------------------------------------------
# 2. NETWORK
# ------------------------------------------------------------------------------
# Standard BYOC: Redpanda creates and manages the VPC with the specified CIDR

module "redpanda_network" {
  source = "../../../../modules/orchestration/redpanda/network"

  name              = var.redpanda_network_name
  resource_group_id = module.redpanda_resource_group.id
  cloud_provider    = "aws"
  region            = var.aws_region
  cluster_type      = "byoc"
  cidr_block        = var.redpanda_cidr_block

  common_tags = var.common_tags

  timeouts = {
    create = "30m"
    delete = "30m"
  }
}

# ------------------------------------------------------------------------------
# 3. CLUSTER
# ------------------------------------------------------------------------------

module "redpanda_cluster" {
  source = "../../../../modules/orchestration/redpanda/cluster"

  name              = var.redpanda_cluster_name
  resource_group_id = module.redpanda_resource_group.id
  network_id        = module.redpanda_network.id
  cloud_provider    = "aws"
  region            = var.aws_region
  cluster_type      = "byoc"
  connection_type   = "private"
  throughput_tier   = var.redpanda_throughput_tier
  zones             = var.redpanda_zones

  allow_deletion   = var.redpanda_allow_deletion
  redpanda_version = var.redpanda_version

  tags = merge(var.common_tags, {
    Name        = var.redpanda_cluster_name
    Environment = var.environment
    Purpose     = "chimera-cdc-to-s3"
  })

  timeouts = {
    create = "60m"
    update = "30m"
    delete = "30m"
  }

  depends_on = [module.redpanda_network]
}

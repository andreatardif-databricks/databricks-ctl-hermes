# ==============================================================================
# LEGACY REDPANDA VPC - TRANSIT GATEWAY CONFIGURATION
# ==============================================================================
# ⚠️  THIS FILE PRESERVES THE OLD VPC CONFIGURATION TO PREVENT BREAKING CHANGES
#
# Original Redpanda Cluster: redpanda-d4rimigoh6b6hpa1dvig
# VPC: vpc-0e8a897eeb7fd0142 (10.50.0.0/16)
# Network ID: d4rimhooh6b6hpa1dvh0
#
# This configuration was moved from the original redpanda_cdc_tgw.tf to preserve
# connectivity for the existing cluster while deploying new infrastructure.
#
# DO NOT MODIFY unless you are intentionally migrating away from the old cluster.
# ==============================================================================

locals {
  # Legacy VPC Configuration (from original deployment)
  legacy_redpanda_vpc_id   = "vpc-0e8a897eeb7fd0142"
  legacy_redpanda_vpc_cidr = "10.50.0.0/16"

  # Private subnets for TGW attachment (one per AZ for redundancy)
  # These are subnets with MapPublicIpOnLaunch=false
  legacy_redpanda_tgw_subnet_ids = [
    "subnet-090ac57ea49b2b133", # us-east-1a (10.50.0.0/24)
    "subnet-0a18e704d42f5a912", # us-east-1b (10.50.12.0/24)
    "subnet-0c5b7f48d1bf5d500", # us-east-1c (10.50.14.0/24)
  ]

  # All private subnet route tables where chimera-dev route should be added
  # These route tables are associated with private subnets in the Redpanda VPC
  legacy_redpanda_route_table_ids = [
    "rtb-0c1ea6355ea750936", # subnet-090ac57ea49b2b133 (us-east-1a)
    "rtb-04ef446a8e6ebc15b", # subnet-008d1310daada838b (us-east-1a)
    "rtb-0434e8b821f3cab2b", # subnet-0a18e704d42f5a912 (us-east-1b)
    "rtb-02664f1323c1035ca", # subnet-02b59e291d1bd5867 (us-east-1b)
    "rtb-0868b4fd7a3e5ade1", # subnet-0c5b7f48d1bf5d500 (us-east-1c)
    "rtb-0e2e076138fdb6cd6", # subnet-01c355ea52b84469e (us-east-1c)
    "rtb-083e8890a7da83695", # subnet-0e98f3d21341097e3 (us-east-1d)
    "rtb-0ddbf668d3678750d", # subnet-08b64d03ac8b8a938 (us-east-1d)
    "rtb-0b9573ed110cb211b", # subnet-09edd941db86a435f (us-east-1f)
    "rtb-0bf8813f914fc7561", # subnet-04f83b932b51c0c4e (us-east-1f)
  ]
}

# ------------------------------------------------------------------------------
# LEGACY TRANSIT GATEWAY MODULE
# ------------------------------------------------------------------------------
# Preserves existing TGW attachment and routes for old Redpanda cluster.
# This prevents breaking changes when deploying new VPC infrastructure.
module "redpanda_cdc_transit_gateway_legacy" {
  source = "../../modules/networking/transit_gateway"

  # Project Configuration
  project_name = var.project_name
  environment  = "${var.environment}-redpanda-cdc-legacy"

  # Existing Transit Gateway (owned by shared-infra account)
  transit_gateway_id = "tgw-0249a7fee2d516c33"

  # Transit Gateway Route Table (managed by shared-infra account)
  # Set to null - shared-infra manages route table associations centrally
  transit_gateway_route_table_id = null

  # Legacy VPC Configuration (hardcoded from original deployment)
  vpc_id          = local.legacy_redpanda_vpc_id
  subnet_ids      = local.legacy_redpanda_tgw_subnet_ids
  route_table_ids = local.legacy_redpanda_route_table_ids

  # Chimera Network CIDRs (route to chimera-dev)
  chimera_dev_cidr         = "10.23.0.0/16"
  enable_chimera_stg_route = false

  common_tags = merge(var.common_tags, {
    Component         = "redpanda-cdc"
    RedpandaClusterId = "d4rimigoh6b6hpa1dvig" # Original cluster
    RedpandaNetworkId = "d4rimhooh6b6hpa1dvh0" # Original network
    VpcCidr           = local.legacy_redpanda_vpc_cidr
    Purpose           = "chimera-dev-database-access"
    VpcMode           = "existing-legacy"
    DeploymentStatus  = "protected-preserve-connectivity"
  })
}

# ------------------------------------------------------------------------------
# OUTPUTS
# ------------------------------------------------------------------------------

output "legacy_tgw_attachment_id" {
  description = "Legacy VPC Transit Gateway attachment ID"
  value       = module.redpanda_cdc_transit_gateway_legacy.transit_gateway_attachment_id
}

output "legacy_route_count" {
  description = "Number of routes managed for legacy VPC"
  value       = length(local.legacy_redpanda_route_table_ids)
}

output "legacy_attachment_info" {
  description = "Complete legacy TGW attachment information"
  value       = module.redpanda_cdc_transit_gateway_legacy.attachment_info
}

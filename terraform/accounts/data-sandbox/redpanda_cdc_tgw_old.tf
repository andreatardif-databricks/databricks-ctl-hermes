# ==============================================================================
# TRANSIT GATEWAY - OLD Redpanda CDC VPC (Preservation)
# ==============================================================================
# This configuration preserves the existing Transit Gateway attachment for
# the OLD Redpanda CDC cluster VPC (10.50.0.0/16).
#
# ⚠️ DO NOT MODIFY - Maintains existing production connectivity
#
# VPC Details:
# - VPC ID: vpc-0e8a897eeb7fd0142
# - CIDR: 10.50.0.0/16
# - Cluster: redpanda-d4rimigoh6b6hpa1dvig
# - Network: d4rimhooh6b6hpa1dvh0
# ==============================================================================

# ------------------------------------------------------------------------------
# TRANSIT GATEWAY ATTACHMENT - OLD VPC (PRESERVED)
# ------------------------------------------------------------------------------
module "redpanda_cdc_transit_gateway" {
  source = "../../modules/networking/transit_gateway"

  project_name = var.project_name
  environment  = "${var.environment}-redpanda-cdc-old"

  # Transit Gateway Configuration
  transit_gateway_id             = "tgw-0249a7fee2d516c33"
  transit_gateway_route_table_id = null

  # OLD VPC Configuration (Hardcoded - Existing Production)
  vpc_id = "vpc-0e8a897eeb7fd0142"

  # TGW Attachment Subnets (3 subnets, one per AZ)
  subnet_ids = [
    "subnet-090ac57ea49b2b133", # us-east-1a
    "subnet-0a18e704d42f5a912", # us-east-1b  
    "subnet-0c5b7f48d1bf5d500", # us-east-1c
  ]

  # Route Tables requiring Chimera Dev routes (10 private subnet route tables)
  route_table_ids = [
    "rtb-0c1ea6355ea750936",
    "rtb-04ef446a8e6ebc15b",
    "rtb-0434e8b821f3cab2b",
    "rtb-02664f1323c1035ca",
    "rtb-0868b4fd7a3e5ade1",
    "rtb-0e2e076138fdb6cd6",
    "rtb-083e8890a7da83695",
    "rtb-0ddbf668d3678750d",
    "rtb-0b9573ed110cb211b",
    "rtb-0bf8813f914fc7561",
  ]

  # Chimera Network CIDRs
  chimera_dev_cidr         = "10.23.0.0/16"
  enable_chimera_stg_route = false

  common_tags = merge(var.common_tags, {
    Component         = "redpanda-cdc"
    VpcMode           = "existing-old-vpc"
    DeploymentStatus  = "protected-do-not-modify"
    VpcCidr           = "10.50.0.0/16"
    RedpandaClusterId = "d4rimigoh6b6hpa1dvig"
    RedpandaNetworkId = "d4rimhooh6b6hpa1dvh0"
    Purpose           = "chimera-dev-database-access"
  })
}

# ------------------------------------------------------------------------------
# OUTPUTS - OLD VPC TGW ATTACHMENT
# ------------------------------------------------------------------------------
output "old_vpc_tgw_attachment_id" {
  description = "OLD VPC Transit Gateway attachment ID (preserved)"
  value       = module.redpanda_cdc_transit_gateway.transit_gateway_attachment_id
}

output "old_vpc_route_count" {
  description = "Number of routes managed for OLD VPC"
  value       = length(module.redpanda_cdc_transit_gateway.routes_created)
}

output "old_vpc_attachment_info" {
  description = "Complete OLD VPC TGW attachment information"
  value       = module.redpanda_cdc_transit_gateway.attachment_info
}

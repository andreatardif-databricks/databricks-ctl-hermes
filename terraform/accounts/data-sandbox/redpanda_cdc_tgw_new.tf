# ==============================================================================
# TRANSIT GATEWAY - NEW Redpanda CDC VPC
# ==============================================================================
# This configuration attaches the NEW Redpanda CDC cluster VPC to the shared
# Transit Gateway, enabling network connectivity to chimera-dev database.
#
# VPC Details:
# - VPC: Created via redpanda_new_vpc module
# - CIDR: 10.51.0.0/16
# - Route Tables: 3 (one per AZ, consolidated design)
# ==============================================================================

# ------------------------------------------------------------------------------
# TRANSIT GATEWAY ATTACHMENT - NEW VPC
# ------------------------------------------------------------------------------
module "redpanda_cdc_transit_gateway_new" {
  source = "../../modules/networking/transit_gateway"

  project_name = var.project_name
  environment  = "${var.environment}-redpanda-cdc-new"

  # Transit Gateway Configuration
  transit_gateway_id             = "tgw-0249a7fee2d516c33"
  transit_gateway_route_table_id = null

  # NEW VPC Configuration (from redpanda_new_vpc module)
  vpc_id          = module.redpanda_new_vpc[0].vpc_id
  subnet_ids      = module.redpanda_new_vpc[0].private_subnet_ids
  route_table_ids = module.redpanda_new_vpc[0].private_route_table_ids

  # Chimera Network CIDRs
  chimera_dev_cidr         = "10.23.0.0/16"
  enable_chimera_stg_route = false

  common_tags = merge(var.common_tags, {
    Component = "redpanda-cdc"
    VpcMode   = "new-vpc"
    VpcCidr   = "10.51.0.0/16"
    Purpose   = "chimera-dev-database-access"
  })
}

# ------------------------------------------------------------------------------
# OUTPUTS - NEW VPC TGW ATTACHMENT
# ------------------------------------------------------------------------------
output "new_vpc_tgw_attachment_id" {
  description = "NEW VPC Transit Gateway attachment ID"
  value       = module.redpanda_cdc_transit_gateway_new.transit_gateway_attachment_id
}

output "new_vpc_route_count" {
  description = "Number of routes managed for NEW VPC"
  value       = length(module.redpanda_cdc_transit_gateway_new.routes_created)
}

output "new_vpc_attachment_info" {
  description = "Complete NEW VPC TGW attachment information"
  value       = module.redpanda_cdc_transit_gateway_new.attachment_info
}

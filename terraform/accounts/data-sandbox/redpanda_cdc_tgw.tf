# ==============================================================================
# TRANSIT GATEWAY - Redpanda CDC Cluster Network Access
# ==============================================================================
# This configuration attaches the Redpanda CDC cluster VPC to the shared
# Transit Gateway, enabling network connectivity to chimera-dev database
# in the preprod account.
#
# Supports two modes:
# 1. Existing VPC (Dev): vpc-0e8a897eeb7fd0142 (10.50.0.0/16)
# 2. New VPC (Stage/Prod): Created via redpanda_vpc_config.tf
#
# VPC configuration is centrally managed by redpanda_vpc_config.tf,
# this file uses its unified locals
# ==============================================================================

# ------------------------------------------------------------------------------
# TRANSIT GATEWAY MODULE
# ------------------------------------------------------------------------------
# Uses unified VPC configuration (from redpanda_vpc_config.tf)
# Automatically adapts to existing or new VPC
module "redpanda_cdc_transit_gateway" {
  source = "../../modules/networking/transit_gateway"

  project_name = var.project_name
  environment  = "${var.environment}-redpanda-cdc"

  # Existing Transit Gateway (owned by shared-infra account)
  transit_gateway_id = "tgw-0249a7fee2d516c33"

  # Transit Gateway Route Table (managed by shared-infra account)
  # Set to null - shared-infra manages route table associations centrally
  transit_gateway_route_table_id = null

  # VPC Configuration - Uses unified locals from redpanda_vpc_config.tf
  vpc_id          = local.redpanda_vpc_id              # ✅ Auto-selects existing or new
  subnet_ids      = local.redpanda_tgw_subnet_ids      # ✅ Auto-queries or creates
  route_table_ids = local.redpanda_route_table_ids     # ✅ Auto-queries or creates

  # Chimera Network CIDRs (route to chimera-dev)
  chimera_dev_cidr = "10.23.0.0/16"

  # Only enable dev for now (staging can be added later if needed)
  enable_chimera_stg_route = false

  common_tags = merge(var.common_tags, {
    Component = "redpanda-cdc"
    VpcMode   = var.redpanda_use_existing_vpc ? "existing" : "new"
    VpcCidr   = local.redpanda_vpc_cidr
    Purpose   = "chimera-dev-database-access"
  })

  # Dependency: If creating new VPC, ensure VPC is created first
  depends_on = var.redpanda_use_existing_vpc ? [] : [module.redpanda_new_vpc]
}


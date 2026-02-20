# ==============================================================================
# VPC PEERING - Redpanda to Chimera Databases
# ==============================================================================
# Connect Redpanda BYOC VPC (10.60.0.0/20) to Chimera Dev and Stage VPCs
# All VPCs are in the same preprod account, so auto_accept = true
# Data sources are defined in data.tf

# ------------------------------------------------------------------------------
# VPC PEERING: Redpanda → Chimera Dev
# ------------------------------------------------------------------------------

module "redpanda_to_chimera_dev_peering" {
  source = "../../../../modules/vpc-peering"

  vpc_id                    = data.aws_vpc.redpanda.id
  vpc_cidr                  = var.redpanda_cidr_block
  requester_route_table_ids = data.aws_route_tables.redpanda.ids

  peer_vpc_id   = var.chimera_dev_vpc_id
  peer_vpc_cidr = var.chimera_dev_vpc_cidr
  accepter_route_table_ids = tolist(toset(concat(
    data.aws_route_tables.chimera_dev_private.ids,
    data.aws_route_tables.chimera_dev_backend.ids
  )))

  peer_owner_id = data.aws_caller_identity.current.account_id
  auto_accept   = true
  peering_name  = "redpanda-to-chimera-dev"

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-chimera-connectivity"
  })
}

# ------------------------------------------------------------------------------
# VPC PEERING: Redpanda → Chimera Stage
# ------------------------------------------------------------------------------

module "redpanda_to_chimera_stage_peering" {
  source = "../../../../modules/vpc-peering"

  vpc_id                    = data.aws_vpc.redpanda.id
  vpc_cidr                  = var.redpanda_cidr_block
  requester_route_table_ids = data.aws_route_tables.redpanda.ids

  peer_vpc_id   = var.chimera_stage_vpc_id
  peer_vpc_cidr = var.chimera_stage_vpc_cidr
  accepter_route_table_ids = tolist(toset(concat(
    data.aws_route_tables.chimera_stg_private.ids,
    data.aws_route_tables.chimera_stg_backend.ids
  )))

  peer_owner_id = data.aws_caller_identity.current.account_id
  auto_accept   = true
  peering_name  = "redpanda-to-chimera-stage"

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-chimera-connectivity"
  })
}

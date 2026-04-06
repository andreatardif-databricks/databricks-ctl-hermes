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
  requester_route_table_ids = data.aws_route_tables.redpanda_private.ids

  peer_vpc_id   = var.chimera_dev_vpc_id
  peer_vpc_cidr = var.chimera_dev_vpc_cidr
  accepter_route_table_ids = tolist(toset(concat(
    data.aws_route_tables.chimera_dev_private.ids,
    data.aws_route_tables.chimera_dev_backend.ids
  )))

  peer_owner_id = data.aws_caller_identity.current.account_id
  auto_accept   = true
  peering_name  = "redpanda-to-chimera-dev"

  security_group_rules = [
    {
      type              = "ingress"
      from_port         = 5432
      to_port           = 5432
      protocol          = "tcp"
      security_group_id = var.chimera_dev_db_security_group_id
      cidr_blocks       = [var.redpanda_cidr_block]
      description       = "PostgreSQL from Redpanda BYOC VPC"
    }
  ]

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-chimera-connectivity"
  })
}

# ------------------------------------------------------------------------------
# VPC PEERING: Redpanda → US-Staging Platform DB (cross-account)
# ------------------------------------------------------------------------------
# Cross-account peering: requester is here (preprod), accepter is in TRM (us-staging).
# Only requester-side routes are added here. Accepter routes + SG rules are in TRM.

module "redpanda_to_us_staging_platformdb_peering" {
  source = "../../../../modules/vpc-peering"

  vpc_id                    = data.aws_vpc.redpanda.id
  vpc_cidr                  = var.redpanda_cidr_block
  requester_route_table_ids = data.aws_route_tables.redpanda_private.ids

  peer_vpc_id   = var.us_staging_platformdb_vpc_id
  peer_vpc_cidr = var.us_staging_platformdb_vpc_cidr
  peer_owner_id = var.us_staging_account_id

  # Cross-account: cannot auto-accept, TRM stack handles acceptance
  auto_accept  = false
  peering_name = "redpanda-to-us-staging-platformdb"

  # Accepter-side routes and SG rules managed in TRM
  accepter_route_table_ids = []
  security_group_rules     = []

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-platformdb-cdc-connectivity"
  })
}

# ------------------------------------------------------------------------------
# VPC PEERING: Redpanda → US-Primary Platform DB (cross-account)
# ------------------------------------------------------------------------------
# Cross-account peering: requester is here (preprod), accepter is in TRM (us-primary).
# Only requester-side routes are added here. Accepter routes + SG rules are in TRM.

module "redpanda_to_us_primary_platformdb_peering" {
  source = "../../../../modules/vpc-peering"

  vpc_id                    = data.aws_vpc.redpanda.id
  vpc_cidr                  = var.redpanda_cidr_block
  requester_route_table_ids = data.aws_route_tables.redpanda_private.ids

  peer_vpc_id   = var.us_primary_platformdb_vpc_id
  peer_vpc_cidr = var.us_primary_platformdb_vpc_cidr
  peer_owner_id = var.us_primary_account_id

  # Cross-account: cannot auto-accept, TRM stack handles acceptance
  auto_accept  = false
  peering_name = "redpanda-to-us-primary-platformdb"

  # Accepter-side routes and SG rules managed in TRM
  accepter_route_table_ids = []
  security_group_rules     = []

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-platformdb-cdc-connectivity"
  })
}

# ------------------------------------------------------------------------------
# VPC PEERING: Redpanda → Chimera Stage
# ------------------------------------------------------------------------------

module "redpanda_to_chimera_stage_peering" {
  source = "../../../../modules/vpc-peering"

  vpc_id                    = data.aws_vpc.redpanda.id
  vpc_cidr                  = var.redpanda_cidr_block
  requester_route_table_ids = data.aws_route_tables.redpanda_private.ids

  peer_vpc_id   = var.chimera_stage_vpc_id
  peer_vpc_cidr = var.chimera_stage_vpc_cidr
  accepter_route_table_ids = tolist(toset(concat(
    data.aws_route_tables.chimera_stg_private.ids,
    data.aws_route_tables.chimera_stg_backend.ids
  )))

  peer_owner_id = data.aws_caller_identity.current.account_id
  auto_accept   = true
  peering_name  = "redpanda-to-chimera-stage"

  security_group_rules = [
    {
      type              = "ingress"
      from_port         = 5432
      to_port           = 5432
      protocol          = "tcp"
      security_group_id = var.chimera_stage_db_security_group_id
      cidr_blocks       = [var.redpanda_cidr_block]
      description       = "PostgreSQL from Redpanda BYOC VPC"
    }
  ]

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-chimera-connectivity"
  })
}

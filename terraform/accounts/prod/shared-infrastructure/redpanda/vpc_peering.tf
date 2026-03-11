# ==============================================================================
# VPC PEERING - Redpanda to Chimera Prod Database
# ==============================================================================
# Connect Redpanda BYOC VPC (10.62.0.0/20) to Chimera Prod VPC
# Both VPCs are in the same prod account, so auto_accept = true
# Data sources are defined in data.tf
# TODO: Uncomment after Redpanda cluster is created and Chimera Prod VPC IDs are known

/*
# ------------------------------------------------------------------------------
# VPC PEERING: Redpanda → Chimera Prod
# ------------------------------------------------------------------------------

module "redpanda_to_chimera_prod_peering" {
  source = "../../../../modules/vpc-peering"

  vpc_id                    = data.aws_vpc.redpanda.id
  vpc_cidr                  = var.redpanda_cidr_block
  requester_route_table_ids = data.aws_route_tables.redpanda_private.ids

  peer_vpc_id   = var.chimera_prod_vpc_id
  peer_vpc_cidr = var.chimera_prod_vpc_cidr
  accepter_route_table_ids = tolist(toset(concat(
    data.aws_route_tables.chimera_prod_private.ids,
    data.aws_route_tables.chimera_prod_backend.ids
  )))

  peer_owner_id = data.aws_caller_identity.current.account_id
  auto_accept   = true
  peering_name  = "redpanda-to-chimera-prod"

  security_group_rules = [
    {
      type              = "ingress"
      from_port         = 5432
      to_port           = 5432
      protocol          = "tcp"
      security_group_id = var.chimera_prod_db_security_group_id
      cidr_blocks       = [var.redpanda_cidr_block]
      description       = "PostgreSQL from Redpanda BYOC VPC"
    }
  ]

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-chimera-connectivity"
  })
}
*/

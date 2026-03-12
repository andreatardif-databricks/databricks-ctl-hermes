# ==============================================================================
# VPC - Dedicated network for platformdb MySQL test environment
# ==============================================================================
# Isolated VPC for the restored staging MySQL cluster. No NAT gateway needed
# since the DB only needs to be reachable from the Redpanda BYOC VPC via peering.
# No public subnets -- this is a private-only database VPC.

module "vpc" {
  source = "../../../modules/vpc"

  project_name = "${var.project_name}-platformdb-test"
  environment  = var.environment

  vpc_cidr             = var.vpc_cidr
  private_subnet_cidrs = var.private_subnet_cidrs
  public_subnet_cidrs  = [] # No public subnets needed

  enable_nat_gateway            = false # DB-only VPC, no internet access needed
  create_estuary_security_group = false # Not an Estuary deployment

  # Minimal VPC endpoints -- only S3 for potential future use
  enable_vpc_endpoints = true
  vpc_endpoints = {
    s3             = true
    ec2            = false
    ssm            = false
    ssmmessages    = false
    ec2messages    = false
    sts            = false
    secretsmanager = false
  }

  common_tags = var.common_tags
}

# ==============================================================================
# VPC PEERING - Redpanda BYOC VPC to platformdb-test VPC
# ==============================================================================
# Redpanda Connect pipelines run in the BYOC VPC and need to reach MySQL on 3306

module "redpanda_to_platformdb_peering" {
  source = "../../../modules/vpc-peering"

  vpc_id                    = data.aws_vpc.redpanda.id
  vpc_cidr                  = var.redpanda_cidr_block
  requester_route_table_ids = data.aws_route_tables.redpanda_private.ids

  peer_vpc_id              = module.vpc.vpc_id
  peer_vpc_cidr            = var.vpc_cidr
  accepter_route_table_ids = module.vpc.private_route_table_ids

  peer_owner_id = data.aws_caller_identity.current.account_id
  auto_accept   = true
  peering_name  = "redpanda-to-platformdb-test"

  security_group_rules = [
    {
      type              = "ingress"
      from_port         = 3306
      to_port           = 3306
      protocol          = "tcp"
      security_group_id = module.aurora_mysql.security_group_id
      cidr_blocks       = [var.redpanda_cidr_block]
      description       = "MySQL from Redpanda BYOC VPC"
    }
  ]

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-platformdb-connectivity"
  })
}

# ==============================================================================
# PRIVATE AI VPC PEERING — ctl-dev <-> ctl-external-contractors
# ==============================================================================
# The shared Private AI service now lives behind an internal NLB in the ctl-dev
# VPC, but v4c traffic originates from the ctl-external-contractors VPC.
# The NLB SG already allows 10.201.0.0/16 on 443; what is missing is the
# VPC-to-VPC network path and reciprocal routes.
# ==============================================================================

data "aws_caller_identity" "current" {}

data "aws_vpc" "private_ai_ctl_dev" {
  filter {
    name   = "vpc-id"
    values = [var.private_ai_vpc_id]
  }
}

data "aws_vpc" "private_ai_contractors" {
  filter {
    name   = "vpc-id"
    values = [var.private_ai_contractors_vpc_id]
  }
}

data "aws_route_table" "private_ai_ctl_dev" {
  for_each  = var.private_ai_subnet_ids
  subnet_id = each.value
}

data "aws_route_table" "private_ai_contractors" {
  for_each  = toset(var.private_ai_contractors_private_subnet_ids)
  subnet_id = each.value
}

module "private_ai_dev_vpc_peering" {
  source = "../../../modules/vpc-peering"

  vpc_id                    = var.private_ai_vpc_id
  vpc_cidr                  = data.aws_vpc.private_ai_ctl_dev.cidr_block
  requester_route_table_ids = tolist(toset([for rt in data.aws_route_table.private_ai_ctl_dev : rt.route_table_id]))

  peer_vpc_id              = var.private_ai_contractors_vpc_id
  peer_vpc_cidr            = data.aws_vpc.private_ai_contractors.cidr_block
  accepter_route_table_ids = tolist(toset([for rt in data.aws_route_table.private_ai_contractors : rt.route_table_id]))

  peer_owner_id = data.aws_caller_identity.current.account_id
  auto_accept   = true
  peering_name  = "private-ai-ctl-dev-to-contractors"

  common_tags = merge(var.common_tags, {
    Purpose = "private-ai-cross-workspace-connectivity"
  })
}

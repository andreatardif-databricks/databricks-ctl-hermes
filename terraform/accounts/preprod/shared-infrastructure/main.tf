# ==============================================================================
# CONVERSATION SIMULATOR API GATEWAY
# ==============================================================================
# API Gateway proxy for Conversation Simulator Lambda Function URL
#
# Architecture:
# - API Gateway in hermes/preprod account
# - Proxies requests to Lambda Function URL in ctl-databricks account
# - Pass-through authentication (Lambda handles app-level auth)
# - CORS handled by Lambda Function URL (removed redundant API Gateway CORS config)
#
# CloudWatch Logging:
# - Account-level IAM role defined in api_gateway_account.tf
# - Role is shared by all API Gateways in this account (AWS limitation)

module "convosim_api_gateway" {
  source = "../../../modules/api-gateway"

  api_name        = "convosim-api"
  api_description = "API Gateway proxy to Conversation Simulator Lambda Function URL"

  stages = var.stages

  common_tags = var.common_tags

  depends_on = [aws_api_gateway_account.this]
}

# ==============================================================================
# VPC PEERING - Redpanda to Chimera Databases
# ==============================================================================
# Connect Redpanda VPC (10.60.0.0/16) to Chimera VPCs for database access
# Both VPCs are in the same preprod account, so we use auto_accept = true

# Data sources to dynamically discover Chimera VPCs and route tables
data "aws_vpc" "chimera_dev" {
  cidr_block = "10.23.0.0/16"
}

data "aws_vpc" "chimera_stage" {
  cidr_block = "10.24.0.0/16"
}

data "aws_route_tables" "chimera_dev" {
  vpc_id = data.aws_vpc.chimera_dev.id

  filter {
    name   = "tag:Name"
    values = ["*private*", "*backend*"]
  }
}

data "aws_route_tables" "chimera_stage" {
  vpc_id = data.aws_vpc.chimera_stage.id

  filter {
    name   = "tag:Name"
    values = ["*private*", "*backend*"]
  }
}

# VPC Peering: Redpanda → Chimera Dev
module "redpanda_to_chimera_dev_peering" {
  source = "../../../modules/vpc-peering"

  # Requester: Redpanda VPC
  vpc_id                    = local.redpanda_vpc_id
  vpc_cidr                  = local.redpanda_vpc_cidr
  requester_route_table_ids = local.redpanda_route_table_ids

  # Accepter: Chimera Dev VPC (dynamically discovered)
  peer_vpc_id              = data.aws_vpc.chimera_dev.id
  peer_vpc_cidr            = data.aws_vpc.chimera_dev.cidr_block
  accepter_route_table_ids = data.aws_route_tables.chimera_dev.ids

  # Same account peering
  peer_owner_id = data.aws_caller_identity.current.account_id
  auto_accept   = true

  peering_name = "redpanda-to-chimera-dev"

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-chimera-connectivity"
  })
}

# VPC Peering: Redpanda → Chimera Stage
module "redpanda_to_chimera_stage_peering" {
  source = "../../../modules/vpc-peering"

  # Requester: Redpanda VPC
  vpc_id                    = local.redpanda_vpc_id
  vpc_cidr                  = local.redpanda_vpc_cidr
  requester_route_table_ids = local.redpanda_route_table_ids

  # Accepter: Chimera Stage VPC (dynamically discovered)
  peer_vpc_id              = data.aws_vpc.chimera_stage.id
  peer_vpc_cidr            = data.aws_vpc.chimera_stage.cidr_block
  accepter_route_table_ids = data.aws_route_tables.chimera_stage.ids

  # Same account peering
  peer_owner_id = data.aws_caller_identity.current.account_id
  auto_accept   = true

  peering_name = "redpanda-to-chimera-stage"

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-chimera-connectivity"
  })
}

# Get current AWS account ID
data "aws_caller_identity" "current" {}

# ==============================================================================
# REDPANDA SECRETS
# ==============================================================================

data "aws_secretsmanager_secret" "redpanda_api_credentials" {
  name = "${var.project_name}-${var.environment}-redpanda-terraform-application-id"
}

data "aws_secretsmanager_secret_version" "redpanda_api_credentials" {
  secret_id = data.aws_secretsmanager_secret.redpanda_api_credentials.id
}

# ==============================================================================
# VPC PEERING - DATA SOURCES
# ==============================================================================
# TODO: Uncomment after Redpanda cluster is created and Chimera Prod VPC IDs are known

/*
# Redpanda BYOC VPC (created and managed by Redpanda agent in our AWS account)
# Filter by redpanda-network-id to uniquely identify this cluster's VPC
data "aws_vpc" "redpanda" {
  filter {
    name   = "tag:redpanda-network-id"
    values = [module.redpanda_network.id]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
}

# Only private route tables (NAT gateway routes) -- excludes public (IGW) and default/unused
data "aws_nat_gateways" "redpanda" {
  vpc_id = data.aws_vpc.redpanda.id

  filter {
    name   = "state"
    values = ["available"]
  }
}

data "aws_route_tables" "redpanda_private" {
  vpc_id = data.aws_vpc.redpanda.id

  filter {
    name   = "route.nat-gateway-id"
    values = data.aws_nat_gateways.redpanda.ids
  }
}

# Chimera Prod route tables
data "aws_route_tables" "chimera_prod_private" {
  vpc_id = var.chimera_prod_vpc_id
  filter {
    name   = "tag:Name"
    values = ["*private*"]
  }
}

data "aws_route_tables" "chimera_prod_backend" {
  vpc_id = var.chimera_prod_vpc_id
  filter {
    name   = "tag:service"
    values = ["backend"]
  }
}
*/

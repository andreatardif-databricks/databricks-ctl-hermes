# ==============================================================================
# DATA SOURCES
# ==============================================================================

data "aws_caller_identity" "current" {}

# Redpanda BYOC VPC (for peering -- pipeline runs here, needs to reach MySQL)
data "aws_vpc" "redpanda" {
  filter {
    name   = "tag:Name"
    values = ["ctl-chimera-preprod-cluster"]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
}

# Redpanda private route tables (for adding peering routes)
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

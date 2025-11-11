
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_availability_zones" "available" {}

# Default VPC (where Aurora PostgreSQL lives)
data "aws_vpc" "default" {
  default = true
}

# Route tables for default VPC
data "aws_route_tables" "default_vpc" {
  vpc_id = data.aws_vpc.default.id
}

# Route tables for Estuary VPC (to be used after VPC module is created)
data "aws_route_tables" "estuary_vpc" {
  vpc_id = module.estuary_vpc.vpc_id

  depends_on = [module.estuary_vpc]
}


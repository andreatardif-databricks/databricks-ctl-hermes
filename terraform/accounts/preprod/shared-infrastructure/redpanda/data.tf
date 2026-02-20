# Get current AWS account ID
data "aws_caller_identity" "current" {}

# ==============================================================================
# REDPANDA SECRETS
# ==============================================================================

data "aws_secretsmanager_secret" "redpanda_api_credentials" {
  name = "redpanda/cloud/api-credentials"
}

data "aws_secretsmanager_secret_version" "redpanda_api_credentials" {
  secret_id = data.aws_secretsmanager_secret.redpanda_api_credentials.id
}

# ==============================================================================
# VPC PEERING - DATA SOURCES
# ==============================================================================

# Redpanda BYOC VPC (created and managed by Redpanda agent in our AWS account)
data "aws_vpc" "redpanda" {
  filter {
    name   = "tag:redpanda-managed"
    values = ["true"]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
}

data "aws_route_tables" "redpanda" {
  vpc_id = data.aws_vpc.redpanda.id
}

# Chimera Dev route tables
data "aws_route_tables" "chimera_dev_private" {
  vpc_id = var.chimera_dev_vpc_id
  filter {
    name   = "tag:Name"
    values = ["*private*"]
  }
}

data "aws_route_tables" "chimera_dev_backend" {
  vpc_id = var.chimera_dev_vpc_id
  filter {
    name   = "tag:service"
    values = ["backend"]
  }
}

# Chimera Stage route tables
data "aws_route_tables" "chimera_stg_private" {
  vpc_id = var.chimera_stage_vpc_id
  filter {
    name   = "tag:Name"
    values = ["*private*"]
  }
}

data "aws_route_tables" "chimera_stg_backend" {
  vpc_id = var.chimera_stage_vpc_id
  filter {
    name   = "tag:service"
    values = ["backend"]
  }
}

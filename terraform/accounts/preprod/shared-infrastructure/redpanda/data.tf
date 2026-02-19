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
# VPC - Query Existing VPC Resources
# ==============================================================================

# Query existing VPC information
data "aws_vpc" "redpanda_existing" {
  count = var.redpanda_use_existing_vpc ? 1 : 0
  id    = var.redpanda_existing_vpc_id
}

# Query Route Table associated with each Private Subnet
data "aws_route_table" "redpanda_existing_private" {
  for_each = var.redpanda_use_existing_vpc ? toset(var.redpanda_existing_subnet_ids) : []

  subnet_id = each.value
}

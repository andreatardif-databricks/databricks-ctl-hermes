# terraform/modules/vpc-peering/main.tf
# VPC Peering module for connecting Estuary VPC to other VPCs

resource "aws_vpc_peering_connection" "this" {
  vpc_id        = var.vpc_id
  peer_vpc_id   = var.peer_vpc_id
  peer_owner_id = var.peer_owner_id
  peer_region   = var.peer_region
  auto_accept   = var.auto_accept

  tags = merge(var.common_tags, {
    Name = "${var.peering_name}-accepter"
  })
}

# Accept the peering connection if auto_accept is true
resource "aws_vpc_peering_connection_accepter" "this" {
  count = var.auto_accept ? 1 : 0

  vpc_peering_connection_id = aws_vpc_peering_connection.this.id
  auto_accept               = true

  tags = merge(var.common_tags, {
    Name = "${var.peering_name}-accepter"
  })
}

# Add routes to the requester VPC route tables
resource "aws_route" "requester" {
  count = length(var.requester_route_table_ids)

  route_table_id            = var.requester_route_table_ids[count.index]
  destination_cidr_block    = var.peer_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.this.id
}

# Add routes to the accepter VPC route tables
resource "aws_route" "accepter" {
  count = length(var.accepter_route_table_ids)

  route_table_id            = var.accepter_route_table_ids[count.index]
  destination_cidr_block    = var.vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.this.id

  depends_on = [
    aws_vpc_peering_connection.this,
    aws_vpc_peering_connection_accepter.this
  ]
}

resource "aws_vpc_peering_connection_options" "requester" {
  # Only set options for same-account peering (auto_accept = true)
  # For cross-account peering, options must be set AFTER manual acceptance
  count = var.requester_allow_remote_dns_resolution && var.auto_accept ? 1 : 0

  vpc_peering_connection_id = aws_vpc_peering_connection.this.id

  requester {
    allow_remote_vpc_dns_resolution = true
  }

  depends_on = [
    aws_vpc_peering_connection_accepter.this
  ]
}

# Security group rules for the peering connection
resource "aws_security_group_rule" "this" {
  count = length(var.security_group_rules)

  type              = var.security_group_rules[count.index].type
  from_port         = var.security_group_rules[count.index].from_port
  to_port           = var.security_group_rules[count.index].to_port
  protocol          = var.security_group_rules[count.index].protocol
  security_group_id = var.security_group_rules[count.index].security_group_id
  cidr_blocks       = var.security_group_rules[count.index].cidr_blocks
  description       = var.security_group_rules[count.index].description
}

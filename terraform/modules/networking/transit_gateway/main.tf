# terraform/modules/networking/transit_gateway/main.tf
#
# Transit Gateway Attachment Module
# Creates a Transit Gateway VPC attachment and configures routing for cross-account access
# to resources in other VPCs connected to the same Transit Gateway.

# Transit Gateway VPC Attachment
# Attaches the data-sandbox VPC to the shared Transit Gateway
resource "aws_ec2_transit_gateway_vpc_attachment" "main" {
  transit_gateway_id = var.transit_gateway_id
  vpc_id             = var.vpc_id
  subnet_ids         = var.subnet_ids

  # DNS support for cross-VPC name resolution
  dns_support = "enable"

  # IPv6 support (disabled by default)
  ipv6_support = var.enable_ipv6 ? "enable" : "disable"

  # Appliance mode (disabled for standard routing)
  appliance_mode_support = "disable"

  # Default route table association and propagation
  transit_gateway_default_route_table_association = var.transit_gateway_default_route_table_association
  transit_gateway_default_route_table_propagation = var.transit_gateway_default_route_table_propagation

  tags = merge(var.common_tags, {
    Name        = "${var.project_name}-${var.environment}-tgw-attachment"
    Description = "Transit Gateway attachment for ${var.project_name} ${var.environment}"
  })
}

# Transit Gateway Route Table Association
# Associates the VPC attachment with a specific Transit Gateway route table
# This enables the Transit Gateway to route traffic to/from this VPC
resource "aws_ec2_transit_gateway_route_table_association" "main" {
  count = var.transit_gateway_route_table_id != null ? 1 : 0

  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.main.id
  transit_gateway_route_table_id = var.transit_gateway_route_table_id
}

# Route to Chimera Dev VPC via Transit Gateway
# Adds route to chimera-dev CIDR (10.23.0.0/16) through the Transit Gateway
resource "aws_route" "to_chimera_dev" {
  count = length(var.route_table_ids)

  route_table_id         = var.route_table_ids[count.index]
  destination_cidr_block = var.chimera_dev_cidr
  transit_gateway_id     = var.transit_gateway_id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.main]
}

# Optional: Route to Chimera Staging VPC via Transit Gateway
# Adds route to chimera-stg CIDR (10.24.0.0/16) through the Transit Gateway
resource "aws_route" "to_chimera_stg" {
  count = var.enable_chimera_stg_route ? length(var.route_table_ids) : 0

  route_table_id         = var.route_table_ids[count.index]
  destination_cidr_block = var.chimera_stg_cidr
  transit_gateway_id     = var.transit_gateway_id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.main]
}

# Optional: Additional custom routes via Transit Gateway
# For any additional VPCs or networks accessible through the Transit Gateway
resource "aws_route" "custom_routes" {
  for_each = var.additional_routes

  route_table_id         = each.value.route_table_id
  destination_cidr_block = each.value.destination_cidr
  transit_gateway_id     = var.transit_gateway_id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.main]
}

# ==============================================================================
# SECURITY GROUPS - Flexible Security Configuration
# ==============================================================================

# Security group for EC2 instance
resource "aws_security_group" "this" {
  count = var.create_security_group ? 1 : 0

  name        = local.security_group_name
  description = var.security_group_description
  vpc_id      = var.vpc_id

  tags = local.security_group_tags

  lifecycle {
    create_before_destroy = true
  }
}

# Ingress rules
resource "aws_security_group_rule" "ingress" {
  count = var.create_security_group ? length(var.security_group_ingress_rules) : 0

  type                     = "ingress"
  from_port                = var.security_group_ingress_rules[count.index].from_port
  to_port                  = var.security_group_ingress_rules[count.index].to_port
  protocol                 = var.security_group_ingress_rules[count.index].protocol
  cidr_blocks              = var.security_group_ingress_rules[count.index].cidr_blocks
  ipv6_cidr_blocks         = var.security_group_ingress_rules[count.index].ipv6_cidr_blocks
  security_group_id        = aws_security_group.this[0].id
  source_security_group_id = var.security_group_ingress_rules[count.index].source_security_group_id
  description              = var.security_group_ingress_rules[count.index].description
}

# Egress rules
resource "aws_security_group_rule" "egress" {
  count = var.create_security_group ? length(var.security_group_egress_rules) : 0

  type                     = "egress"
  from_port                = var.security_group_egress_rules[count.index].from_port
  to_port                  = var.security_group_egress_rules[count.index].to_port
  protocol                 = var.security_group_egress_rules[count.index].protocol
  cidr_blocks              = var.security_group_egress_rules[count.index].cidr_blocks
  ipv6_cidr_blocks         = var.security_group_egress_rules[count.index].ipv6_cidr_blocks
  security_group_id        = aws_security_group.this[0].id
  source_security_group_id = var.security_group_egress_rules[count.index].destination_security_group_id
  description              = var.security_group_egress_rules[count.index].description
}

# Optional: Allow EC2 to connect to database security group
resource "aws_security_group_rule" "database_access" {
  count = local.enable_database_access && var.create_security_group ? 1 : 0

  type                     = "ingress"
  from_port                = var.database_config.port
  to_port                  = var.database_config.port
  protocol                 = "tcp"
  security_group_id        = var.database_config.security_group_id
  source_security_group_id = aws_security_group.this[0].id
  description              = "Allow EC2 instance to connect to database"
}

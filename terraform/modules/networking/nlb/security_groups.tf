# ==============================================================================
# SECURITY GROUPS - NLB Ingress/Egress Control
# ==============================================================================

# Security group for the NLB itself (controls who can reach the load balancer)
resource "aws_security_group" "this" {
  name        = "${local.name_prefix}-nlb-sg"
  description = "Security group for ${local.name_prefix} NLB"
  vpc_id      = var.vpc_id

  tags = merge(local.base_tags, {
    Name = "${local.name_prefix}-nlb-sg"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# Ingress — CIDR-based (e.g., VPC CIDRs for cross-workspace access)
resource "aws_security_group_rule" "ingress_cidr" {
  for_each = toset(var.allowed_cidr_blocks)

  type              = "ingress"
  from_port         = local.effective_listener_port
  to_port           = local.effective_listener_port
  protocol          = "tcp"
  cidr_blocks       = [each.value]
  security_group_id = aws_security_group.this.id
  description       = "Allow inbound from ${each.value}"
}

# Ingress — security-group-based
resource "aws_security_group_rule" "ingress_sg" {
  for_each = toset(var.allowed_security_group_ids)

  type                     = "ingress"
  from_port                = local.effective_listener_port
  to_port                  = local.effective_listener_port
  protocol                 = "tcp"
  source_security_group_id = each.value
  security_group_id        = aws_security_group.this.id
  description              = "Allow inbound from SG ${each.value}"
}

# Egress — to named target security group (preferred when target_security_group_id is set)
resource "aws_security_group_rule" "egress_to_targets_sg" {
  count = var.target_security_group_id != null ? 1 : 0

  type                     = "egress"
  from_port                = var.target_port
  to_port                  = var.target_port
  protocol                 = "tcp"
  source_security_group_id = var.target_security_group_id
  security_group_id        = aws_security_group.this.id
  description              = "Allow NLB egress to target instances on port ${var.target_port}"
}

# Egress — open to all (fallback when no target SG is provided, e.g. IP target type without known SG)
resource "aws_security_group_rule" "egress_to_targets_all" {
  count = var.target_security_group_id == null ? 1 : 0

  type              = "egress"
  from_port         = var.target_port
  to_port           = var.target_port
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.this.id
  description       = "Allow NLB egress to targets on port ${var.target_port}"
}

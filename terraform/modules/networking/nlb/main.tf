# ==============================================================================
# NETWORK LOAD BALANCER
# ==============================================================================

# Network Load Balancer
resource "aws_lb" "this" {
  name               = local.name_prefix
  load_balancer_type = "network"
  internal           = var.internal
  subnets            = var.subnet_ids
  security_groups    = [aws_security_group.this.id]

  enable_cross_zone_load_balancing = var.enable_cross_zone_load_balancing
  enable_deletion_protection       = var.enable_deletion_protection

  tags = local.base_tags
}

# Target Group
resource "aws_lb_target_group" "this" {
  name        = local.name_prefix
  port        = var.target_port
  protocol    = "TCP"
  target_type = var.target_type
  vpc_id      = var.vpc_id

  deregistration_delay = var.deregistration_delay

  health_check {
    protocol            = local.health_check_protocol
    port                = local.health_check_port
    path                = var.health_check.path
    interval            = var.health_check.interval
    healthy_threshold   = var.health_check.healthy_threshold
    unhealthy_threshold = var.health_check.unhealthy_threshold
  }

  tags = local.base_tags

  lifecycle {
    create_before_destroy = true
  }
}

# Listener (TLS:443 or TCP:listener_port)
resource "aws_lb_listener" "this" {
  load_balancer_arn = aws_lb.this.arn
  port              = local.effective_listener_port
  protocol          = local.effective_listener_protocol
  certificate_arn   = var.enable_tls ? var.certificate_arn : null

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this.arn
  }

  tags = local.base_tags
}

# Target Group Attachments — one per target
resource "aws_lb_target_group_attachment" "this" {
  for_each = { for idx, t in var.targets : idx => t }

  target_group_arn = aws_lb_target_group.this.arn
  target_id        = each.value.id
  port             = var.target_port
}

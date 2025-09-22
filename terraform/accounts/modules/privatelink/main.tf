# terraform/accounts/modules/privatelink/main.tf
# PrivateLink module for exposing services to Estuary

# Data source to get availability zone IDs
data "aws_availability_zones" "available" {
  state = "available"
}

# VPC Endpoint Service for exposing internal services to Estuary
resource "aws_vpc_endpoint_service" "estuary" {
  count = length(var.service_configurations)

  acceptance_required        = var.require_acceptance
  network_load_balancer_arns = [var.service_configurations[count.index].nlb_arn]
  
  # Allow Estuary's account to create VPC endpoints to this service
  allowed_principals = [
    "arn:aws:iam::${var.estuary_account_id}:root"
  ]

  tags = merge(var.common_tags, {
    Name    = "estuary-privatelink-${var.service_configurations[count.index].name}"
    Purpose = "privatelink-service-${var.service_configurations[count.index].name}"
    Service = var.service_configurations[count.index].name
  })
}

# Optional: Network Load Balancer for your internal service
# (only if you don't already have one)
resource "aws_lb" "internal_service" {
  count = var.create_nlb ? length(var.service_configurations) : 0

  name               = "estuary-${var.service_configurations[count.index].name}-nlb"
  internal           = true
  load_balancer_type = "network"
  subnets            = var.private_subnet_ids

  enable_deletion_protection = false

  tags = merge(var.common_tags, {
    Name    = "estuary-${var.service_configurations[count.index].name}-nlb"
    Purpose = "privatelink-nlb"
    Service = var.service_configurations[count.index].name
  })
}

# Target group for the NLB (example for database)
resource "aws_lb_target_group" "internal_service" {
  count = var.create_nlb ? length(var.service_configurations) : 0

  name     = "estuary-${var.service_configurations[count.index].name}-tg"
  port     = var.service_configurations[count.index].port
  protocol = var.service_configurations[count.index].protocol
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = var.service_configurations[count.index].health_check_path
    port                = "traffic-port"
    protocol            = var.service_configurations[count.index].protocol
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = merge(var.common_tags, {
    Name    = "estuary-${var.service_configurations[count.index].name}-tg"
    Purpose = "privatelink-target-group"
    Service = var.service_configurations[count.index].name
  })
}

# Listener for the NLB
resource "aws_lb_listener" "internal_service" {
  count = var.create_nlb ? length(var.service_configurations) : 0

  load_balancer_arn = aws_lb.internal_service[count.index].arn
  port              = var.service_configurations[count.index].port
  protocol          = var.service_configurations[count.index].protocol

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.internal_service[count.index].arn
  }
}

# Target group attachment (you'll need to specify your actual targets)
# This is just an example - you'd attach your actual service instances/IPs
resource "aws_lb_target_group_attachment" "internal_service" {
  count = var.create_nlb && length(var.target_attachments) > 0 ? length(var.target_attachments) : 0

  target_group_arn = aws_lb_target_group.internal_service[var.target_attachments[count.index].service_index].arn
  target_id        = var.target_attachments[count.index].target_id
  port             = var.target_attachments[count.index].port
}

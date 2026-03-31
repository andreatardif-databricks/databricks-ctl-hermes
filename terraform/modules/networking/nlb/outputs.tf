# ==============================================================================
# OUTPUTS - Network Load Balancer Module
# ==============================================================================

output "lb_arn" {
  description = "ARN of the Network Load Balancer"
  value       = aws_lb.this.arn
}

output "lb_dns_name" {
  description = "DNS name of the Network Load Balancer"
  value       = aws_lb.this.dns_name
}

output "lb_zone_id" {
  description = "Canonical hosted zone ID of the NLB (used in Route53 alias records)"
  value       = aws_lb.this.zone_id
}

output "target_group_arn" {
  description = "ARN of the target group"
  value       = aws_lb_target_group.this.arn
}

output "security_group_id" {
  description = "ID of the NLB's security group"
  value       = aws_security_group.this.id
}

output "listener_arn" {
  description = "ARN of the NLB listener"
  value       = aws_lb_listener.this.arn
}

# terraform/accounts/modules/privatelink/outputs.tf

output "vpc_endpoint_service_names" {
  description = "Service names for VPC endpoint services (what Estuary needs)"
  value       = aws_vpc_endpoint_service.estuary[*].service_name
}

output "vpc_endpoint_service_arns" {
  description = "ARNs of the VPC endpoint services"
  value       = aws_vpc_endpoint_service.estuary[*].arn
}

output "availability_zone_ids" {
  description = "Availability zone IDs where services are available (what Estuary needs)"
  value       = data.aws_availability_zones.available.zone_ids
}

output "network_load_balancer_arns" {
  description = "ARNs of created Network Load Balancers"
  value       = var.create_nlb ? aws_lb.internal_service[*].arn : []
}

output "estuary_privatelink_info" {
  description = "Complete information to provide to Estuary for PrivateLink setup"
  value = {
    for i, service in var.service_configurations : service.name => {
      service_name        = aws_vpc_endpoint_service.estuary[i].service_name
      availability_zones  = data.aws_availability_zones.available.zone_ids
      port               = service.port
      protocol           = service.protocol
    }
  }
}

# terraform/modules/networking/transit_gateway/outputs.tf

output "transit_gateway_attachment_id" {
  description = "ID of the Transit Gateway VPC attachment"
  value       = aws_ec2_transit_gateway_vpc_attachment.main.id
}

output "transit_gateway_id" {
  description = "ID of the Transit Gateway"
  value       = var.transit_gateway_id
}

# State is not directly available on the resource
# output "transit_gateway_attachment_state" {
#   description = "State of the Transit Gateway VPC attachment"
#   value       = aws_ec2_transit_gateway_vpc_attachment.main.state
# }

output "routes_created" {
  description = "Information about routes created via Transit Gateway"
  value = {
    chimera_dev_routes = length(aws_route.to_chimera_dev)
    chimera_stg_routes = length(aws_route.to_chimera_stg)
    custom_routes      = length(aws_route.custom_routes)
  }
}

output "attachment_info" {
  description = "Complete Transit Gateway attachment information"
  value = {
    attachment_id          = aws_ec2_transit_gateway_vpc_attachment.main.id
    vpc_id                 = var.vpc_id
    subnet_ids             = var.subnet_ids
    transit_gateway_id     = var.transit_gateway_id
    chimera_dev_cidr       = var.chimera_dev_cidr
    chimera_stg_cidr       = var.chimera_stg_cidr
    dns_support            = "enable"
  }
}

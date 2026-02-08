# terraform/modules/vpc/outputs.tf

output "vpc_arn" {
  description = "ARN of the VPC"
  value       = var.use_existing_vpc ? null : aws_vpc.main[0].arn
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = local.vpc_id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = var.use_existing_vpc ? null : aws_vpc.main[0].cidr_block
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = local.private_subnet_ids
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = var.use_existing_vpc ? [] : aws_subnet.public[*].id
}

output "private_subnet_cidrs" {
  description = "CIDR blocks of the private subnets"
  value       = var.use_existing_vpc ? [] : aws_subnet.private[*].cidr_block
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway"
  value       = var.use_existing_vpc ? null : aws_internet_gateway.main[0].id
}

output "nat_gateway_ids" {
  description = "IDs of the NAT Gateways"
  value       = var.use_existing_vpc ? [] : aws_nat_gateway.main[*].id
}

output "estuary_security_group_id" {
  description = "ID of the security group for Estuary resources"
  value       = var.use_existing_vpc || !var.create_estuary_security_group ? null : try(aws_security_group.estuary[0].id, null)
}

output "private_route_table_ids" {
  description = "IDs of the private route tables"
  value       = var.use_existing_vpc ? var.existing_route_table_ids : aws_route_table.private[*].id
}

output "public_route_table_id" {
  description = "ID of the public route table"
  value       = var.use_existing_vpc ? null : aws_route_table.public[0].id
}

# Information to provide to Estuary
output "estuary_setup_info" {
  description = "Information needed by Estuary for setup"
  value = var.use_existing_vpc || !var.create_estuary_security_group ? null : {
    vpc_id            = aws_vpc.main[0].id
    subnet_ids        = aws_subnet.private[*].id
    security_group_id = try(aws_security_group.estuary[0].id, null)
    region            = data.aws_region.current.name
  }
}

# VPC Endpoint IDs
output "vpc_endpoint_ids" {
  description = "Map of VPC endpoint IDs"
  value = {
    s3             = length(aws_vpc_endpoint.s3) > 0 ? aws_vpc_endpoint.s3[0].id : null
    ec2            = length(aws_vpc_endpoint.ec2) > 0 ? aws_vpc_endpoint.ec2[0].id : null
    ssm            = length(aws_vpc_endpoint.ssm) > 0 ? aws_vpc_endpoint.ssm[0].id : null
    ssmmessages    = length(aws_vpc_endpoint.ssmmessages) > 0 ? aws_vpc_endpoint.ssmmessages[0].id : null
    ec2messages    = length(aws_vpc_endpoint.ec2messages) > 0 ? aws_vpc_endpoint.ec2messages[0].id : null
    sts            = length(aws_vpc_endpoint.sts) > 0 ? aws_vpc_endpoint.sts[0].id : null
    secretsmanager = length(aws_vpc_endpoint.secretsmanager) > 0 ? aws_vpc_endpoint.secretsmanager[0].id : null
  }
}

# VPC Endpoint DNS Names (for use when private_dns is disabled)
output "vpc_endpoint_dns_names" {
  description = "Map of VPC endpoint DNS names (first DNS entry for each endpoint)"
  value = {
    secretsmanager = length(aws_vpc_endpoint.secretsmanager) > 0 ? aws_vpc_endpoint.secretsmanager[0].dns_entry[0].dns_name : null
    ec2            = length(aws_vpc_endpoint.ec2) > 0 ? aws_vpc_endpoint.ec2[0].dns_entry[0].dns_name : null
    ssm            = length(aws_vpc_endpoint.ssm) > 0 ? aws_vpc_endpoint.ssm[0].dns_entry[0].dns_name : null
    ssmmessages    = length(aws_vpc_endpoint.ssmmessages) > 0 ? aws_vpc_endpoint.ssmmessages[0].dns_entry[0].dns_name : null
    ec2messages    = length(aws_vpc_endpoint.ec2messages) > 0 ? aws_vpc_endpoint.ec2messages[0].dns_entry[0].dns_name : null
    sts            = length(aws_vpc_endpoint.sts) > 0 ? aws_vpc_endpoint.sts[0].dns_entry[0].dns_name : null
  }
}

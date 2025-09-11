# terraform/modules/vpc/outputs.tf

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = aws_subnet.private[*].id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = aws_subnet.public[*].id
}

output "private_subnet_cidrs" {
  description = "CIDR blocks of the private subnets"
  value       = aws_subnet.private[*].cidr_block
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway"
  value       = aws_internet_gateway.main.id
}

output "nat_gateway_ids" {
  description = "IDs of the NAT Gateways"
  value       = aws_nat_gateway.main[*].id
}

output "estuary_security_group_id" {
  description = "ID of the security group for Estuary resources"
  value       = aws_security_group.estuary.id
}

output "estuary_cross_account_role_arn" {
  description = "ARN of the cross-account role for Estuary"
  value       = aws_iam_role.estuary_cross_account.arn
}

output "estuary_cross_account_role_name" {
  description = "Name of the cross-account role for Estuary"
  value       = aws_iam_role.estuary_cross_account.name
}

# Information to provide to Estuary
output "estuary_setup_info" {
  description = "Information needed by Estuary for setup"
  value = {
    vpc_id                = aws_vpc.main.id
    subnet_ids            = aws_subnet.private[*].id
    security_group_id     = aws_security_group.estuary.id
    cross_account_role_arn = aws_iam_role.estuary_cross_account.arn
    region                = data.aws_region.current.name
  }
}
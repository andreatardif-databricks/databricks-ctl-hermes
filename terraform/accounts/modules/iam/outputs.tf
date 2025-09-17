output "estuary_cross_account_role_arn" {
  description = "ARN of the Estuary cross-account VPC endpoint access role"
  value       = aws_iam_role.estuary_cross_account_vpc_endpoint.arn
}

output "estuary_cross_account_role_name" {
  description = "Name of the Estuary cross-account VPC endpoint access role"
  value       = aws_iam_role.estuary_cross_account_vpc_endpoint.name
}

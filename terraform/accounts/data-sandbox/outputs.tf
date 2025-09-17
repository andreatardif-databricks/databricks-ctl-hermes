output "estuary_setup_info" {
  description = "Information needed by Estuary for setup"
  value = module.estuary_vpc.estuary_setup_info
}

output "estuary_cross_account_vpc_endpoint_role_arn" {
  description = "ARN of the Estuary cross-account VPC endpoint access role"
  value       = module.estuary_iam.estuary_cross_account_role_arn
}

output "estuary_cross_account_role_arn" {
  description = "ARN of the cross-account role for Estuary (from IAM module)"
  value       = module.estuary_iam.estuary_cross_account_role_arn
}

output "estuary_cross_account_role_name" {
  description = "Name of the cross-account role for Estuary (from IAM module)"
  value       = module.estuary_iam.estuary_cross_account_role_name
}

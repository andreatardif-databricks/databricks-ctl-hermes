output "state_bucket_name" {
  description = "Name of the S3 bucket for Terraform state"
  value       = module.terraform_state_bucket.bucket_name
}

output "state_bucket_arn" {
  description = "ARN of the S3 bucket for Terraform state"
  value       = module.terraform_state_bucket.bucket_arn
}

output "account_id" {
  description = "AWS account ID"
  value       = local.account_id
}

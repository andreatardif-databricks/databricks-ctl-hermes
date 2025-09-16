# terraform/bootstrap/data-sandbox/outputs.tf

# S3 Backend Configuration
output "s3_bucket_name" {
  description = "Name of the S3 bucket for Terraform state"
  value       = aws_s3_bucket.terraform_state.bucket
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket for Terraform state"
  value       = aws_s3_bucket.terraform_state.arn
}

output "dynamodb_table_name" {
  description = "Name of the DynamoDB table for Terraform locks"
  value       = aws_dynamodb_table.terraform_locks.name
}

output "dynamodb_table_arn" {
  description = "ARN of the DynamoDB table for Terraform locks"
  value       = aws_dynamodb_table.terraform_locks.arn
}

# IAM Role Information
output "terraform_deploy_role_arn" {
  description = "ARN of the Terraform deployment role"
  value       = aws_iam_role.terraform_deploy.arn
}

output "terraform_deploy_role_name" {
  description = "Name of the Terraform deployment role"
  value       = aws_iam_role.terraform_deploy.name
}

# GitHub OIDC Provider (if created)
output "github_oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider"
  value       = var.create_github_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : null
}

# KMS Key (if created)
output "kms_key_arn" {
  description = "ARN of the KMS key for state encryption"
  value       = var.enable_kms_encryption ? aws_kms_key.terraform_state[0].arn : null
}

output "kms_key_alias" {
  description = "Alias of the KMS key for state encryption"
  value       = var.enable_kms_encryption ? aws_kms_alias.terraform_state[0].name : null
}

# Backend Configuration for Copy-Paste
output "backend_config" {
  description = "Backend configuration for other environments"
  value = {
    bucket         = aws_s3_bucket.terraform_state.bucket
    region         = var.aws_region
    dynamodb_table = aws_dynamodb_table.terraform_locks.name
    encrypt        = true
    profile        = var.aws_profile
  }
}

# Complete backend block for copy-paste
output "backend_config_block" {
  description = "Complete backend configuration block for copy-paste"
  value = <<-EOT
terraform {
  backend "s3" {
    bucket         = "${aws_s3_bucket.terraform_state.bucket}"
    key            = "${var.environment}/terraform.tfstate"
    region         = "${var.aws_region}"
    profile        = "${var.aws_profile}"
    encrypt        = true
    dynamodb_table = "${aws_dynamodb_table.terraform_locks.name}"
    
    # To use the deployment role instead of profile:
    # role_arn = "${aws_iam_role.terraform_deploy.arn}"
  }
}
EOT
}

# AWS Profile Configuration for Local Use
output "aws_profile_config" {
  description = "AWS profile configuration to add to ~/.aws/config"
  value = <<-EOT
# Add this to your ~/.aws/config file
[profile ${var.project_name}-${var.environment}-deploy]
role_arn = ${aws_iam_role.terraform_deploy.arn}
source_profile = ${var.aws_profile}
region = ${var.aws_region}
EOT
}

# Account Information
output "aws_account_id" {
  description = "AWS Account ID where resources were created"
  value       = data.aws_caller_identity.current.account_id
}

output "aws_region" {
  description = "AWS Region where resources were created"
  value       = data.aws_region.current.name
}

# External Data Plane Access Role Information
output "external_data_plane_role_arn" {
  description = "ARN of the external data plane access role - share this with the third party"
  value       = aws_iam_role.external_data_plane_access.arn
}

output "external_data_plane_role_name" {
  description = "Name of the external data plane access role"
  value       = aws_iam_role.external_data_plane_access.name
}

output "external_data_plane_external_id" {
  description = "External ID for the data plane role - share this with the third party"
  value       = var.external_data_plane_external_id
  sensitive   = true
}
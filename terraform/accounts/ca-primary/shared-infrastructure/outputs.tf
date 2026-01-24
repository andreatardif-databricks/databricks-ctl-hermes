# ==============================================================================
# OUTPUTS - ca-primary Account
# ==============================================================================

# ------------------------------------------------------------------------------
# ECR Outputs
# ------------------------------------------------------------------------------

output "ecr_repository_url" {
  description = "URL of the ECR repository for Lambda container images"
  value       = module.khp_export_ecr.repository_url
}

output "ecr_repository_arn" {
  description = "ARN of the ECR repository"
  value       = module.khp_export_ecr.repository_arn
}

# ------------------------------------------------------------------------------
# Lambda Outputs
# ------------------------------------------------------------------------------

output "lambda_function_name" {
  description = "Name of the KHP export Lambda function"
  value       = module.khp_webchat_export_lambda.lambda_function_name
}

output "lambda_function_arn" {
  description = "ARN of the KHP export Lambda function"
  value       = module.khp_webchat_export_lambda.lambda_function_arn
}

output "lambda_role_arn" {
  description = "ARN of the Lambda execution role"
  value       = module.khp_webchat_export_lambda.lambda_role_arn
}

output "cloudwatch_log_group_name" {
  description = "Name of the CloudWatch log group"
  value       = module.khp_webchat_export_lambda.cloudwatch_log_group_name
}

# ------------------------------------------------------------------------------
# Security Group Outputs
# ------------------------------------------------------------------------------

output "lambda_security_group_id" {
  description = "Security group ID for Lambda function"
  value       = module.khp_export_lambda_sg.security_group_id
}

# ------------------------------------------------------------------------------
# VPC Endpoint Outputs
# ------------------------------------------------------------------------------

output "secretsmanager_vpc_endpoint_url" {
  description = "VPC endpoint URL for Secrets Manager (use in Lambda code when private_dns is disabled)"
  value       = "https://${module.vpc_endpoints.vpc_endpoint_dns_names.secretsmanager}"
}

# ------------------------------------------------------------------------------
# Manual Invocation Command
# ------------------------------------------------------------------------------

output "manual_invocation_command" {
  description = "AWS CLI command to manually invoke the Lambda function"
  value       = "aws lambda invoke --function-name ${module.khp_webchat_export_lambda.lambda_function_name} --region ${var.aws_region} --profile ca-primary response.json"
}

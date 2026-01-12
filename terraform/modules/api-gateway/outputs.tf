# ==============================================================================
# API GATEWAY MODULE OUTPUTS
# ==============================================================================

output "rest_api_id" {
  description = "ID of the REST API Gateway"
  value       = aws_api_gateway_rest_api.this.id
}

output "rest_api_arn" {
  description = "ARN of the REST API Gateway"
  value       = aws_api_gateway_rest_api.this.arn
}

output "stage_invoke_urls" {
  description = "Map of stage names to their invoke URLs (use these for consumers)"
  value = {
    for stage_name, stage in aws_api_gateway_stage.this : stage_name => stage.invoke_url
  }
}

output "stage_names" {
  description = "List of API Gateway stage names"
  value       = keys(aws_api_gateway_stage.this)
}

output "deployment_id" {
  description = "ID of the API Gateway deployment"
  value       = aws_api_gateway_deployment.this.id
}

output "cloudwatch_log_group_arns" {
  description = "Map of stage names to CloudWatch log group ARNs"
  value = {
    for stage_name, log_group in aws_cloudwatch_log_group.api_gateway : stage_name => log_group.arn
  }
}

output "cloudwatch_role_arn" {
  description = "ARN of the IAM role for API Gateway CloudWatch logging"
  value       = aws_iam_role.api_gateway_cloudwatch.arn
}

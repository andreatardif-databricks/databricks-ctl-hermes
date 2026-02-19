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
  description = "Map of stage names to CloudWatch access log group ARNs"
  value = {
    for stage_name, log_group in aws_cloudwatch_log_group.api_gateway : stage_name => log_group.arn
  }
}

output "cloudwatch_log_group_names" {
  description = "Map of stage names to CloudWatch access log group names"
  value = {
    for stage_name, log_group in aws_cloudwatch_log_group.api_gateway : stage_name => log_group.name
  }
}

output "execution_log_group_arns" {
  description = "Map of stage names to CloudWatch execution log group ARNs (only stages with logging enabled)"
  value = {
    for stage_name, log_group in aws_cloudwatch_log_group.execution_logs : stage_name => log_group.arn
  }
}

output "execution_log_group_names" {
  description = "Map of stage names to CloudWatch execution log group names (only stages with logging enabled)"
  value = {
    for stage_name, log_group in aws_cloudwatch_log_group.execution_logs : stage_name => log_group.name
  }
}

# ==============================================================================
# API KEY OUTPUTS
# ==============================================================================

output "api_key_ids" {
  description = "Map of API key name to API key ID"
  value       = { for name, key in aws_api_gateway_api_key.this : name => key.id }
}

output "api_key_values" {
  description = "Map of API key name to API key value (sensitive)"
  value       = { for name, key in aws_api_gateway_api_key.this : name => key.value }
  sensitive   = true
}

output "usage_plan_id" {
  description = "ID of the API Gateway usage plan (empty string if no API keys configured)"
  value       = length(aws_api_gateway_usage_plan.this) > 0 ? aws_api_gateway_usage_plan.this[0].id : ""
}

# ==============================================================================
# SECRETS MANAGER OUTPUTS
# ==============================================================================

output "api_key_secret_arns" {
  description = "Map of API key name to Secrets Manager secret ARN"
  value       = { for name, secret in aws_secretsmanager_secret.api_key : name => secret.arn }
}

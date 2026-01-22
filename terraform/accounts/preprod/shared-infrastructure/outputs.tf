# ==============================================================================
# API GATEWAY OUTPUTS
# ==============================================================================

output "api_gateway_id" {
  description = "ID of the API Gateway"
  value       = module.convosim_api_gateway.rest_api_id
}

output "api_gateway_invoke_urls" {
  description = "Map of stage names to their invoke URLs - share these with consumers"
  value       = module.convosim_api_gateway.stage_invoke_urls
}

output "api_gateway_stage_names" {
  description = "List of API Gateway stage names"
  value       = module.convosim_api_gateway.stage_names
}

output "api_gateway_cloudwatch_role_arn" {
  description = "ARN of the IAM role for API Gateway CloudWatch logging (account-wide)"
  value       = module.api_gateway_cloudwatch_role.role_arn
}

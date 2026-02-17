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

# ==============================================================================
# CONVOSIM LAMBDA OUTPUTS
# ==============================================================================

output "convosim_lambda_function_name" {
  description = "The name of the ConvoSim Lambda Function"
  value       = module.convosim_lambda.lambda_function_name
}

# ==============================================================================
# CUSTOM DOMAIN OUTPUTS
# ==============================================================================

output "ai_api_custom_domain" {
  description = "Custom domain name for the AI API"
  value       = module.ai_api_custom_domain.domain_name
}

output "ai_api_regional_domain_name" {
  description = "Regional domain name for the AI API custom domain"
  value       = module.ai_api_custom_domain.regional_domain_name
}

output "ai_api_certificate_arn" {
  description = "ARN of the ACM certificate for the AI API custom domain"
  value       = module.ai_api_certificate.validated_certificate_arn
}

# ==============================================================================
# API KEY OUTPUTS
# ==============================================================================

output "convosim_api_key_values" {
  description = "API key values for ConvoSim API Gateway — share with consumers"
  value       = module.convosim_api_gateway.api_key_values
  sensitive   = true
}

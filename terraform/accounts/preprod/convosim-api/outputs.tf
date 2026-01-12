# ==============================================================================
# API GATEWAY OUTPUTS
# ==============================================================================

output "api_gateway_id" {
  description = "ID of the API Gateway"
  value       = module.convosim_api_gateway.rest_api_id
}

output "api_gateway_invoke_url" {
  description = "Full invoke URL for the API Gateway (includes stage) - share this with consumers"
  value       = module.convosim_api_gateway.stage_invoke_url
}

output "api_gateway_stage_name" {
  description = "Name of the API Gateway stage"
  value       = module.convosim_api_gateway.stage_name
}

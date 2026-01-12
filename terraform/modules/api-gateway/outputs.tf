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

output "stage_invoke_url" {
  description = "Invoke URL for the API Gateway stage (use this for consumers)"
  value       = aws_api_gateway_stage.this.invoke_url
}

output "stage_name" {
  description = "Name of the API Gateway stage"
  value       = aws_api_gateway_stage.this.stage_name
}

output "deployment_id" {
  description = "ID of the API Gateway deployment"
  value       = aws_api_gateway_deployment.this.id
}

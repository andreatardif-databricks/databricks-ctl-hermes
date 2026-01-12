# ==============================================================================
# CONVERSATION SIMULATOR API GATEWAY
# ==============================================================================
# API Gateway proxy for Conversation Simulator Lambda Function URL
#
# Architecture:
# - API Gateway in hermes/preprod account
# - Proxies requests to Lambda Function URL in ctl-databricks account
# - Pass-through authentication (Lambda handles app-level auth)
# - CORS enabled for cross-origin requests

module "convosim_api_gateway" {
  source = "../../../modules/api-gateway"

  api_name        = "convosim-api"
  api_description = "API Gateway proxy to Conversation Simulator Lambda Function URL"

  integration_uri = var.lambda_function_url
  stage_name      = var.stage_name

  common_tags = var.common_tags
}

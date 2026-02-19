# ==============================================================================
# CONVERSATION SIMULATOR API GATEWAY
# ==============================================================================
# API Gateway proxy for Conversation Simulator Lambda
#
# Architecture:
# - API Gateway in hermes/preprod account
# - Proxies requests to ConvoSim Lambda (AWS_PROXY integration)
# - Authentication enforced at API Gateway level via API Keys + Usage Plans
# - CORS: OPTIONS preflight via MOCK integration, Lambda injects headers on responses (DATA-1675)
#
# CloudWatch Logging:
# - Account-level IAM role defined in api_gateway_account.tf
# - Role is shared by all API Gateways in this account (AWS limitation)

module "convosim_api_gateway" {
  source = "../../../modules/api-gateway"

  api_name        = "convosim-api"
  api_description = "API Gateway proxy to Conversation Simulator Lambda"

  lambda_invoke_arn    = module.convosim_lambda.lambda_invoke_arn
  lambda_function_name = module.convosim_lambda.lambda_function_name

  stages = var.stages

  datadog_forwarder_name = var.datadog_forwarder_name

  common_tags = var.common_tags

  # API Key authentication — replaces Lambda-level auth
  api_keys = [
    {
      name        = "dataeng-dev-key"
      description = "API key for Data Engineering team (preprod/dev)"
    }
  ]

  # Persist API key values in Secrets Manager for CI and consumer access
  api_key_secret_name_prefix = "convosim/api-gateway/keys"

  usage_plan_name = "convosim-usage-plan"

  routes = [
    { path = "api/v2/texter_simulator", method = "POST" },
    { path = "api/v1/summary/invocation", method = "POST" },
    { path = "api/v1/texter_simulator_training", method = "POST" },
    { path = "api/v1/message_monitoring", method = "POST" },
    { path = "api/v1/texter_simulator", method = "POST" },
    { path = "api/v1/conversation_monitoring", method = "POST" },
  ]

  depends_on = [aws_api_gateway_account.this]
}

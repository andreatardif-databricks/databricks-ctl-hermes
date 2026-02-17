# ==============================================================================
# CONVERSATION SIMULATOR API GATEWAY
# ==============================================================================
# API Gateway proxy for Conversation Simulator Lambda Function URL
#
# Architecture:
# - API Gateway in hermes/preprod account
# - Proxies requests to Lambda Function URL in ctl-databricks account
# - Pass-through authentication (Lambda handles app-level auth)
# - CORS handled by Lambda Function URL (removed redundant API Gateway CORS config)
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

  depends_on = [aws_api_gateway_account.this, module.convosim_lambda]
}

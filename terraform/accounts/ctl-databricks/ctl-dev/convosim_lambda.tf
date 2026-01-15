# ==============================================================================
# CONVOSIM LAMBDA - ENDPOINT API ROUTER
# ==============================================================================
# Business logic Lambda for ConvoSim (texter_simulator) serving endpoints.
# Provides reverse proxy with guardrails, authentication, and request transformation.
#
# Related: docs/mlops/business-logic-lambda-architecture.md
# Migration: docs/mlops/convosim-lambda-migration-strategy.md
# ==============================================================================

locals {
  # Lambda configuration
  lambda_workspace = "ctl-dev"
  lambda_env       = "dev"
  lambda_customer  = "ctl"
  lambda_region    = var.aws_region

  # Databricks endpoint URL for texter_simulator
  texter_simulator_endpoint_url = "https://dbc-e9387fef-8cf9.cloud.databricks.com/serving-endpoints/texter_simulator_llm_v2/invocations"
}

# ------------------------------------------------------------------------------
# Secrets Manager - Service Principal Tokens & API Keys
# ------------------------------------------------------------------------------
module "convosim_secrets" {
  source = "../../../modules/lambda/secrets-manager"

  workspace_name = "ctl-dev-us-east-1"
  workspace      = local.lambda_workspace
  environment    = local.lambda_env
  customer       = local.lambda_customer

  secrets = [
    {
      service_name = "api/v2/texter_simulator"
      custom_tags = {
        service_group   = "texter_simulator"
        service_name    = "texter_simulator_llm"
        service_version = "v2"
      }
      parameters = [
        {
          name          = "service-principal-token"
          description   = "Databricks service principal OBO token for texter_simulator_llm_v2 endpoint authentication"
          secret_string = "PLACEHOLDER_TOKEN_REPLACE_MANUALLY" # TODO: Replace with actual OBO token
        }
      ]
    },
    {
      service_name = "api/v1/router"
      custom_tags = {
        service_group   = "texter_simulator"
        service_name    = "api_router"
        service_version = "v1"
      }
      parameters = [
        {
          name          = "router_api_key"
          description   = "API key for router Lambda authentication"
          secret_string = "PLACEHOLDER_API_KEY_REPLACE_MANUALLY" # TODO: Replace with actual API key
        }
      ]
    }
  ]

  custom_tags = {
    component = "convosim-lambda"
  }
}

# ------------------------------------------------------------------------------
# SSM Parameters - Endpoint URLs & Secret ARNs
# ------------------------------------------------------------------------------
module "convosim_ssm_parameters" {
  source = "../../../modules/lambda/ssm-parameters"

  workspace_name = "ctl-dev-us-east-1"
  workspace      = local.lambda_workspace
  environment    = local.lambda_env
  customer       = local.lambda_customer

  ssm_parameters = [
    {
      service_name = "api/v2/texter_simulator"
      custom_tags = {
        service_group   = "texter_simulator"
        service_name    = "texter_simulator_llm"
        service_version = "v2"
      }
      parameters = [
        {
          name        = "endpoint_url"
          description = "Databricks serving endpoint URL for texter_simulator_llm_v2"
          type        = "String"
          value       = local.texter_simulator_endpoint_url
        },
        {
          name        = "endpoint_bearer_token_link"
          description = "ARN of the Secrets Manager secret containing the Databricks bearer token"
          type        = "String"
          value       = module.convosim_secrets.secret_arns[0]
        }
      ]
    },
    {
      service_name = "api/v1/router"
      custom_tags = {
        service_group   = "texter_simulator"
        service_name    = "api_router"
        service_version = "v1"
      }
      parameters = [
        {
          name        = "router_api_key_arn"
          description = "ARN of the Secrets Manager secret containing the router API key"
          type        = "String"
          value       = module.convosim_secrets.secret_arns[1]
        }
      ]
    }
  ]

  custom_tags = {
    component = "convosim-lambda"
  }
}

# ------------------------------------------------------------------------------
# Lambda Function - Endpoint API Router
# ------------------------------------------------------------------------------
module "convosim_lambda" {
  source = "../../../modules/lambda/api-router"

  # Lambda configuration
  lambda_function_name = "api_router"
  lambda_handler       = "router.main"
  lambda_source_dir    = "${path.module}/../../../lambdas/endpoint_api"
  lambda_runtime       = "python3.8"
  lambda_timeout       = 800
  lambda_memory_size   = 256

  # Environment
  service_name   = "serving_endpoint"
  workspace      = local.lambda_workspace
  workspace_name = "ctl-dev-us-east-1"
  environment    = local.lambda_env
  customer       = local.lambda_customer
  region         = local.lambda_region

  # Lambda environment variables
  lambda_env_variables = {
    WORKSPACE = "ctl-dev-us-east-1"
  }

  # Function URL (public HTTPS endpoint with custom auth)
  create_function_url = true
  cors_allow_origins  = ["*"]
  cors_allow_methods  = ["POST", "GET"]

  # IAM permissions
  ssm_parameter_arns  = module.convosim_ssm_parameters.parameter_arns
  secret_manager_arns = module.convosim_secrets.secret_arns

  # Tags
  custom_tags = {
    service_group   = "texter_simulator"
    service_name    = "api_router"
    service_version = "v1"
    component       = "convosim-lambda"
  }

  depends_on = [
    module.convosim_secrets,
    module.convosim_ssm_parameters
  ]
}

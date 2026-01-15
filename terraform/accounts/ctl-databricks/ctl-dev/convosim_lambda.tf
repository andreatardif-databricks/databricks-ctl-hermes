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
  convosim_workspace_name = "ctl-dev-us-east-1"
  convosim_workspace      = "ctl-dev"

  # Databricks endpoint URL for texter_simulator
  texter_simulator_endpoint_url = "https://dbc-e9387fef-8cf9.cloud.databricks.com/serving-endpoints/texter_simulator_llm_v2/invocations"
}

# ------------------------------------------------------------------------------
# Secrets Manager - Service Principal OBO Token
# ------------------------------------------------------------------------------
module "convosim_secret_obo_token" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "${local.convosim_workspace_name}/api/v2/texter_simulator/service-principal-token"
  secret_description = "Databricks service principal OBO token for texter_simulator_llm_v2 endpoint authentication. Managed by Terraform."
  secret_value       = "PLACEHOLDER_TOKEN_REPLACE_MANUALLY" # TODO: Replace with actual OBO token

  ignore_secret_changes = true # Prevent Terraform from overwriting manually rotated tokens

  purpose_tag = "convosim-lambda"
  common_tags = merge(var.common_tags, {
    service_group   = "texter_simulator"
    service_name    = "texter_simulator_llm"
    service_version = "v2"
    component       = "convosim-lambda"
  })
}

# ------------------------------------------------------------------------------
# Secrets Manager - Router API Key
# ------------------------------------------------------------------------------
module "convosim_secret_api_key" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "${local.convosim_workspace_name}/api/v1/router/router_api_key"
  secret_description = "API key for router Lambda authentication. Managed by Terraform."
  secret_value       = "PLACEHOLDER_API_KEY_REPLACE_MANUALLY" # TODO: Replace with actual API key

  ignore_secret_changes = true # Prevent Terraform from overwriting manually rotated keys

  purpose_tag = "convosim-lambda"
  common_tags = merge(var.common_tags, {
    service_group   = "texter_simulator"
    service_name    = "api_router"
    service_version = "v1"
    component       = "convosim-lambda"
  })
}

# ------------------------------------------------------------------------------
# SSM Parameters - Endpoint URLs & Secret ARNs
# ------------------------------------------------------------------------------
resource "aws_ssm_parameter" "texter_simulator_endpoint_url" {
  name        = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_url"
  description = "Databricks serving endpoint URL for texter_simulator_llm_v2. Managed by Terraform."
  type        = "String"
  value       = local.texter_simulator_endpoint_url

  tags = merge(var.common_tags, {
    service_group   = "texter_simulator"
    service_name    = "texter_simulator_llm"
    service_version = "v2"
    component       = "convosim-lambda"
  })
}

resource "aws_ssm_parameter" "texter_simulator_bearer_token_link" {
  name        = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_bearer_token_link"
  description = "ARN of the Secrets Manager secret containing the Databricks bearer token. Managed by Terraform."
  type        = "String"
  value       = module.convosim_secret_obo_token.secret_arn

  tags = merge(var.common_tags, {
    service_group   = "texter_simulator"
    service_name    = "texter_simulator_llm"
    service_version = "v2"
    component       = "convosim-lambda"
  })
}

resource "aws_ssm_parameter" "router_api_key_arn" {
  name        = "/${local.convosim_workspace_name}/api/v1/router/router_api_key_arn"
  description = "ARN of the Secrets Manager secret containing the router API key. Managed by Terraform."
  type        = "String"
  value       = module.convosim_secret_api_key.secret_arn

  tags = merge(var.common_tags, {
    service_group   = "texter_simulator"
    service_name    = "api_router"
    service_version = "v1"
    component       = "convosim-lambda"
  })
}

# ------------------------------------------------------------------------------
# Lambda Function - Endpoint API Router
# ------------------------------------------------------------------------------
module "convosim_lambda" {
  source = "../../../modules/compute/lambda"

  # Project naming
  project_name  = "ctl"
  environment   = "dev"
  function_name = "serving-endpoint-api-router"

  # Lambda configuration - Zip deployment
  package_type = "Zip"
  source_dir   = "${path.module}/../../../lambdas/endpoint_api"
  handler      = "router.main"
  runtime      = "python3.8"

  lambda_timeout     = 800
  lambda_memory_size = 256

  # Lambda environment variables
  lambda_environment_variables = {
    WORKSPACE = local.convosim_workspace_name
  }

  # Function URL (public HTTPS endpoint with custom auth)
  create_function_url = true
  function_url_cors_config = {
    allow_credentials = true
    allow_origins     = ["*"]
    allow_methods     = ["POST", "GET"]
    allow_headers     = ["*"]
  }

  # IAM permissions for SSM and Secrets Manager
  additional_iam_policy_statements = [
    {
      Effect = "Allow"
      Action = [
        "ssm:GetParameter",
        "ssm:GetParameters",
        "ssm:GetParametersByPath"
      ]
      Resource = [
        aws_ssm_parameter.texter_simulator_endpoint_url.arn,
        aws_ssm_parameter.texter_simulator_bearer_token_link.arn,
        aws_ssm_parameter.router_api_key_arn.arn,
        "arn:aws:ssm:${var.aws_region}:*:parameter/${local.convosim_workspace_name}/api/*"
      ]
    },
    {
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue"
      ]
      Resource = [
        module.convosim_secret_obo_token.secret_arn,
        module.convosim_secret_api_key.secret_arn
      ]
    }
  ]

  # Region and tags
  aws_region = var.aws_region
  common_tags = merge(var.common_tags, {
    service_group   = "texter_simulator"
    service_name    = "api_router"
    service_version = "v1"
    component       = "convosim-lambda"
  })

  depends_on = [
    module.convosim_secret_obo_token,
    module.convosim_secret_api_key,
    aws_ssm_parameter.texter_simulator_endpoint_url,
    aws_ssm_parameter.texter_simulator_bearer_token_link,
    aws_ssm_parameter.router_api_key_arn
  ]
}

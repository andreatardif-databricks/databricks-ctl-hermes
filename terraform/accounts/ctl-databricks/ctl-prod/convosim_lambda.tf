# ==============================================================================
# CONVOSIM LAMBDA - ENDPOINT API ROUTER (PRODUCTION)
# ==============================================================================
# Business logic Lambda for ConvoSim (texter_simulator) serving endpoints.
# Provides reverse proxy with guardrails, authentication, and request transformation.
#
# Related: docs/mlops/business-logic-lambda-architecture.md
# Promotion: docs/mlops/convosim-lambda-prod-promotion-plan.md
# ==============================================================================

locals {
  # Lambda configuration - derived from terraform.tfvars
  convosim_workspace_name = "${var.workspace_name}-${var.region}" # e.g., "ctl-prod-us-east-1"
  convosim_workspace      = var.workspace_name                    # e.g., "ctl-prod"

  # Databricks endpoint URL for texter_simulator (in ctl-prod workspace)
  # Databricks Host: dbc-4c23fcf2-fac4.cloud.databricks.com
  texter_simulator_endpoint_url = "https://dbc-4c23fcf2-fac4.cloud.databricks.com/serving-endpoints/texter_simulator_llm_v2/invocations"

  # Databricks endpoint URL for message_monitoring_llm (in ctl-prod workspace)
  # Note: For ctl-prod, message_monitoring_llm will be deployed in ctl-prod workspace
  message_monitoring_endpoint_url = "https://dbc-4c23fcf2-fac4.cloud.databricks.com/serving-endpoints/message_monitoring_llm/invocations"
}

# ------------------------------------------------------------------------------
# Data Source - OBO Token for texter_simulator (to be created)
# ------------------------------------------------------------------------------
# The service principal and OBO token will be created for ctl-prod environment
# These secrets will be created by the infrastructure setup
data "aws_secretsmanager_secret" "obo_token" {
  name = "${local.convosim_workspace_name}/api/v2/texter_simulator/service-principal-token"
}

# ------------------------------------------------------------------------------
# Data Source - Router API Key (to be created)
# ------------------------------------------------------------------------------
# The router API key is used to authenticate incoming requests to the Lambda
data "aws_secretsmanager_secret" "router_api_key" {
  name = "${local.convosim_workspace_name}/api/v1/router/router_api_key"
}

# ------------------------------------------------------------------------------
# Data Source - OBO Token for message_monitoring_llm (to be created)
# ------------------------------------------------------------------------------
# This token will be created for ctl-prod environment
locals {
  enable_message_monitoring_access = true
}

data "aws_secretsmanager_secret" "message_monitoring_obo_token" {
  count = local.enable_message_monitoring_access ? 1 : 0
  name  = "${local.convosim_workspace_name}/api/v1/message_monitoring/service-principal-token"
}

# ------------------------------------------------------------------------------
# SSM Parameters - Created by Hermes for ConvoSim Lambda
# ------------------------------------------------------------------------------
# These parameters store the endpoint URLs and secret ARNs for the Lambda to consume

# Texter Simulator Endpoint Configuration
module "texter_simulator_endpoint_url" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_url"
  parameter_description = "Databricks serving endpoint URL for texter_simulator_llm_v2 in ctl-prod"
  parameter_type        = "String"
  parameter_value       = local.texter_simulator_endpoint_url

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    purpose   = "texter-simulator-endpoint-config"
  }
}

module "texter_simulator_bearer_token_link" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_bearer_token_link"
  parameter_description = "Secrets Manager ARN for texter_simulator_llm_v2 OBO token"
  parameter_type        = "String"
  parameter_value       = data.aws_secretsmanager_secret.obo_token.arn

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    purpose   = "texter-simulator-token-link"
  }
}

# Message Monitoring Endpoint Configuration
module "message_monitoring_endpoint_url" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v1/message_monitoring/endpoint_url"
  parameter_description = "Databricks serving endpoint URL for message_monitoring_llm in ctl-prod"
  parameter_type        = "String"
  parameter_value       = local.message_monitoring_endpoint_url

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    purpose   = "message-monitoring-endpoint-config"
  }
}

module "message_monitoring_bearer_token_link" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v1/message_monitoring/endpoint_bearer_token_link"
  parameter_description = "Secrets Manager ARN for message_monitoring_llm OBO token"
  parameter_type        = "String"
  parameter_value       = local.enable_message_monitoring_access ? data.aws_secretsmanager_secret.message_monitoring_obo_token[0].arn : ""

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    purpose   = "message-monitoring-token-link"
  }
}

# Router API Key ARN
module "router_api_key_arn" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v1/router/router_api_key_arn"
  parameter_description = "Secrets Manager ARN for router API key"
  parameter_type        = "String"
  parameter_value       = data.aws_secretsmanager_secret.router_api_key.arn

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    purpose   = "router-api-key-link"
  }
}

# ------------------------------------------------------------------------------
# Lambda Function - Endpoint API Router (Production)
# ------------------------------------------------------------------------------
# IMPORTANT: If you change 'environment' or 'function_name' values below,
# you must also update the corresponding default in the GitHub Actions workflow:
# .github/workflows/convosim-lambda-deploy-ctl-prod.yml (lambda_name input)
# Format: {environment}-{function_name}
# ------------------------------------------------------------------------------
module "convosim_lambda" {
  source = "../../../modules/compute/lambda"

  # Project naming - matches pattern: ctl-prod-us-east-1-serving_endpoint-api_router
  project_name  = local.convosim_workspace_name # "ctl-prod-us-east-1"
  environment   = "serving_endpoint"
  function_name = "api_router"

  # Lambda configuration - Zip deployment (code deployed via GitHub Actions)
  package_type = "Zip"
  handler      = "router.main"
  runtime      = "python3.12"

  lambda_timeout     = 800
  lambda_memory_size = 512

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
        module.texter_simulator_endpoint_url.parameter_arn,
        module.texter_simulator_bearer_token_link.parameter_arn,
        module.message_monitoring_endpoint_url.parameter_arn,
        module.message_monitoring_bearer_token_link.parameter_arn,
        module.router_api_key_arn.parameter_arn,
        "arn:aws:ssm:${var.aws_region}:*:parameter/${local.convosim_workspace_name}/api/*"
      ]
    },
    {
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue"
      ]
      Resource = concat(
        [
          data.aws_secretsmanager_secret.obo_token.arn,
          data.aws_secretsmanager_secret.router_api_key.arn,
        ],
        local.enable_message_monitoring_access ? [data.aws_secretsmanager_secret.message_monitoring_obo_token[0].arn] : []
      )
    }
  ]

  # Region and tags
  aws_region = var.aws_region
  common_tags = merge(var.common_tags, {
    service_group   = "texter_simulator"
    service_name    = "api_router"
    service_version = "v1"
    component       = "convosim-lambda"
    environment     = "production"
  })

  depends_on = [
    module.texter_simulator_endpoint_url,
    module.texter_simulator_bearer_token_link,
    module.message_monitoring_endpoint_url,
    module.message_monitoring_bearer_token_link,
    module.router_api_key_arn
  ]
}

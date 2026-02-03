# ==============================================================================
# CONVOSIM LAMBDA - ENDPOINT API ROUTER (CTL-PROD)
# ==============================================================================
# Business logic Lambda for ConvoSim serving endpoints in production.
# Provides reverse proxy with guardrails, authentication, and request transformation.
#
# Related: docs/mlops/business-logic-lambda-architecture.md
# ==============================================================================

locals {
  # Lambda configuration - derived from workspace vars
  convosim_workspace_name = "${local.workspace_vars.workspace}-${local.workspace_vars.region}" # "ctl-prod-us-east-1"
  convosim_workspace      = local.workspace_vars.workspace                                     # "ctl-prod"
}

# ==============================================================================
# SERVICE PRINCIPAL - TEXTER SIMULATOR (EXISTING)
# ==============================================================================
# Reference existing service principal and OBO token used by the existing Lambda
# Both old and new Lambdas will share the same Databricks credentials

# Reference existing OBO token secret (shared with existing Lambda)
data "aws_secretsmanager_secret" "texter_simulator_obo_token" {
  name = "${local.workspace_vars.workspace}/api/v2/texter_simulator/service-principal-token"
}

# ==============================================================================
# SSM PARAMETERS - TEXTER SIMULATOR ENDPOINT (EXISTING)
# ==============================================================================
# Reference existing SSM parameters created by prior deployments

data "aws_ssm_parameter" "texter_simulator_endpoint_url" {
  name = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_url"
}

data "aws_ssm_parameter" "texter_simulator_bearer_token_link" {
  name = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_bearer_token_link"
}

# ==============================================================================
# SSM PARAMETERS - MESSAGE MONITORING ENDPOINT
# ==============================================================================
# Reference the service principal created in serving_endpoint.tf (PR2)

module "message_monitoring_endpoint_url" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v1/message_monitoring/endpoint_url"
  parameter_description = "Databricks serving endpoint URL for message_monitoring_llm"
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
  parameter_value       = aws_secretsmanager_secret.message_monitoring_obo_token.arn

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    purpose   = "message-monitoring-token-link"
  }
}

# ==============================================================================
# ROUTER API KEY (EXISTING)
# ==============================================================================
# Reference existing router API key created by prior deployments

data "aws_secretsmanager_secret" "router_api_key" {
  name = "${local.convosim_workspace_name}/api/v1/router/router_api_key"
}

data "aws_ssm_parameter" "router_api_key_arn" {
  name = "/${local.convosim_workspace_name}/api/v1/router/router_api_key_arn"
}

# ==============================================================================
# LAMBDA FUNCTION - ENDPOINT API ROUTER
# ==============================================================================
# IMPORTANT: If you change 'environment' or 'function_name' values below,
# you must also update the corresponding default in the GitHub Actions workflow:
# .github/workflows/convosim-lambda-deploy.yml (lambda_name input)
# Format: {workspace_name}-{region}-{environment}-{function_name}
# ==============================================================================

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
        data.aws_ssm_parameter.texter_simulator_endpoint_url.arn,
        data.aws_ssm_parameter.texter_simulator_bearer_token_link.arn,
        module.message_monitoring_endpoint_url.parameter_arn,
        module.message_monitoring_bearer_token_link.parameter_arn,
        data.aws_ssm_parameter.router_api_key_arn.arn,
        "arn:aws:ssm:${var.aws_region}:*:parameter/${local.convosim_workspace_name}/api/*"
      ]
    },
    {
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue"
      ]
      Resource = [
        data.aws_secretsmanager_secret.texter_simulator_obo_token.arn,
        aws_secretsmanager_secret.message_monitoring_obo_token.arn,
        data.aws_secretsmanager_secret.router_api_key.arn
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
    module.message_monitoring_endpoint_url,
    module.message_monitoring_bearer_token_link
  ]
}

# ==============================================================================
# OUTPUTS
# ==============================================================================

output "lambda_function_name" {
  description = "Name of the ConvoSim Lambda function"
  value       = module.convosim_lambda.lambda_function_name
}

output "lambda_function_url" {
  description = "Function URL for invoking the Lambda"
  value       = module.convosim_lambda.lambda_function_url
}

output "router_api_key_secret_arn" {
  description = "ARN of the router API key secret"
  value       = data.aws_secretsmanager_secret.router_api_key.arn
  sensitive   = true
}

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

  # Databricks endpoint URL for texter_simulator (in ctl-dev workspace)
  texter_simulator_endpoint_url = "https://dbc-e9387fef-8cf9.cloud.databricks.com/serving-endpoints/texter_simulator_llm_v2/invocations"
}

# ------------------------------------------------------------------------------
# Data Source - Existing OBO Token from wakanda deployment
# ------------------------------------------------------------------------------
# The service principal and OBO token were created by wakanda's terragrunt.
# Path: provisioning/workspaces/ctl-dev/ai-api-middleware/secrets/
# We reference the existing secret rather than creating a duplicate.
data "aws_secretsmanager_secret" "obo_token" {
  name = "${local.convosim_workspace_name}/api/v2/texter_simulator/service-principal-token"
}

# ------------------------------------------------------------------------------
# SSM Parameters - Endpoint URLs & Secret ARNs
# ------------------------------------------------------------------------------
module "ssm_texter_simulator_endpoint_url" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_url"
  parameter_description = "Databricks serving endpoint URL for texter_simulator_llm_v2. Managed by Terraform."
  parameter_value       = local.texter_simulator_endpoint_url

  common_tags = var.common_tags
  parameter_tags = {
    service_group   = "texter_simulator"
    service_name    = "texter_simulator_llm"
    service_version = "v2"
    component       = "convosim-lambda"
  }
}

module "ssm_texter_simulator_bearer_token_link" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_bearer_token_link"
  parameter_description = "ARN of the Secrets Manager secret containing the Databricks bearer token. References existing secret from wakanda deployment."
  parameter_value       = data.aws_secretsmanager_secret.obo_token.arn

  common_tags = var.common_tags
  parameter_tags = {
    service_group   = "texter_simulator"
    service_name    = "texter_simulator_llm"
    service_version = "v2"
    component       = "convosim-lambda"
  }
}

module "ssm_router_api_key_arn" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v1/router/router_api_key_arn"
  parameter_description = "ARN of the Secrets Manager secret containing the router API key. Uses same OBO token as Databricks auth (matching wakanda approach)."
  parameter_value       = data.aws_secretsmanager_secret.obo_token.arn # Same token used for both - matches wakanda's TODO

  common_tags = var.common_tags
  parameter_tags = {
    service_group   = "texter_simulator"
    service_name    = "api_router"
    service_version = "v1"
    component       = "convosim-lambda"
  }
}

# ------------------------------------------------------------------------------
# SSM Parameters - Summary Endpoint (for bl_summaries)
# ------------------------------------------------------------------------------
module "ssm_summary_endpoint_url" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v1/summary/endpoint_url"
  parameter_description = "Databricks serving endpoint URL for summary invocation. Managed by Terraform."
  parameter_value       = local.texter_simulator_endpoint_url # Same endpoint as texter_simulator

  common_tags = var.common_tags
  parameter_tags = {
    service_group   = "texter_simulator"
    service_name    = "summary_llm"
    service_version = "v1"
    component       = "convosim-lambda"
  }
}

module "ssm_summary_bearer_token_link" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v1/summary/endpoint_bearer_token_link"
  parameter_description = "ARN of the Secrets Manager secret containing the Databricks bearer token for summary endpoint."
  parameter_value       = data.aws_secretsmanager_secret.obo_token.arn

  common_tags = var.common_tags
  parameter_tags = {
    service_group   = "texter_simulator"
    service_name    = "summary_llm"
    service_version = "v1"
    component       = "convosim-lambda"
  }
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
        module.ssm_texter_simulator_endpoint_url.parameter_arn,
        module.ssm_texter_simulator_bearer_token_link.parameter_arn,
        module.ssm_router_api_key_arn.parameter_arn,
        module.ssm_summary_endpoint_url.parameter_arn,
        module.ssm_summary_bearer_token_link.parameter_arn,
        "arn:aws:ssm:${var.aws_region}:*:parameter/${local.convosim_workspace_name}/api/*"
      ]
    },
    {
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue"
      ]
      Resource = [
        data.aws_secretsmanager_secret.obo_token.arn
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
    module.ssm_texter_simulator_endpoint_url,
    module.ssm_texter_simulator_bearer_token_link,
    module.ssm_router_api_key_arn,
    module.ssm_summary_endpoint_url,
    module.ssm_summary_bearer_token_link
  ]
}

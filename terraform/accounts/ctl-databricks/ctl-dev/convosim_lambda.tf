# ==============================================================================
# IMPORTS - Removed (resources don't exist in AWS yet)
# ==============================================================================
# These import blocks were removed because the resources don't exist in AWS.
# This is a new deployment, not a migration from existing Wakanda resources.
# The Lambda and associated resources will be created from scratch.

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
  # Lambda configuration - derived from terraform.tfvars
  convosim_workspace_name = "${var.workspace_name}-${var.region}" # e.g., "ctl-dev-us-east-1"
  convosim_workspace      = var.workspace_name                    # e.g., "ctl-dev"

  # Databricks endpoint URL for texter_simulator (in ctl-dev workspace).
  # Migrated from the provisioned-throughput texter_simulator_llm_v2 endpoint
  # to the pay-per-token databricks-meta-llama-3-3-70b-instruct endpoint (DATA-1970).
  texter_simulator_endpoint_url = "https://dbc-e9387fef-8cf9.cloud.databricks.com/serving-endpoints/databricks-meta-llama-3-3-70b-instruct/invocations"

  # Databricks endpoint URL for summary (in ctl-dev workspace).
  # Already pay-per-token (databricks-claude-haiku-4-5) from DATA-1790; migrated
  # into Hermes here alongside texter_simulator so the URL can be managed here.
  summary_endpoint_url = "https://dbc-e9387fef-8cf9.cloud.databricks.com/serving-endpoints/databricks-claude-haiku-4-5/invocations"

  # Databricks endpoint URL for message_monitoring_llm (in ctl-datascience workspace)
  message_monitoring_endpoint_url = "https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/message_monitoring_llm/invocations"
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
# Data Source - Router API Key from wakanda deployment
# ------------------------------------------------------------------------------
# The router API key is used to authenticate incoming requests to the Lambda.
# Path: provisioning/workspaces/ctl-dev/ai-api-middleware/secrets/
data "aws_secretsmanager_secret" "router_api_key" {
  name = "${local.convosim_workspace_name}/api/v1/router/router_api_key"
}

# ------------------------------------------------------------------------------
# Data Source - OBO Token for message_monitoring_llm (ctl-datascience workspace)
# ------------------------------------------------------------------------------
# This token is created by hermes in ctl-datascience workspace (api-router service principal)
# Used to authenticate with Databricks API for message_monitoring_llm endpoint
locals {
  enable_message_monitoring_access = true # Enabled after ctl-datascience deployment
}

data "aws_secretsmanager_secret" "message_monitoring_obo_token" {
  count = local.enable_message_monitoring_access ? 1 : 0
  name  = "/databricks/ctl-datascience/api-router/token"
}

# ------------------------------------------------------------------------------
# SSM Parameter - texter_simulator endpoint URL (Hermes-managed, DATA-1970)
# ------------------------------------------------------------------------------
# Migrated from Wakanda to Hermes so the URL can be updated here. The import
# block adopts the existing Wakanda-created parameter at the same SSM path to
# avoid Lambda code changes. Wakanda's terraform state still references this
# parameter but is no longer applied; the Wakanda workspace will be decommissioned
# soon, at which point the stale state entry disappears with it.
import {
  to = module.texter_simulator_endpoint_url.aws_ssm_parameter.this
  id = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_url"
}

module "texter_simulator_endpoint_url" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_url"
  parameter_description = "Databricks serving endpoint URL for texter_simulator"
  parameter_type        = "String"
  parameter_value       = local.texter_simulator_endpoint_url

  common_tags = var.common_tags
  parameter_tags = {
    component       = "convosim-lambda"
    service_group   = "texter_simulator"
    service_name    = "texter_simulator_llm"
    service_version = "v2"
  }
}

# ------------------------------------------------------------------------------
# SSM Parameter - summary endpoint URL (Hermes-managed, DATA-1970)
# ------------------------------------------------------------------------------
# Migrated from Wakanda to Hermes alongside texter_simulator. Value unchanged
# (already pay-per-token from DATA-1790). Same dual-ownership note applies:
# Wakanda's state still has this entry but is no longer applied.
import {
  to = module.summary_endpoint_url.aws_ssm_parameter.this
  id = "/${local.convosim_workspace_name}/api/v1/summary/endpoint_url"
}

module "summary_endpoint_url" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v1/summary/endpoint_url"
  parameter_description = "Databricks serving endpoint URL for summary"
  parameter_type        = "String"
  parameter_value       = local.summary_endpoint_url

  common_tags = var.common_tags
  parameter_tags = {
    component       = "convosim-lambda"
    service_group   = "texter_simulator"
    service_name    = "summary_llm"
    service_version = "v1"
  }
}

# ------------------------------------------------------------------------------
# SSM Parameters - Data Sources (Read Existing from Wakanda)
# ------------------------------------------------------------------------------
# These parameters already exist in AWS (created by wakanda).
# We use data sources to read them rather than creating new ones.
data "aws_ssm_parameter" "texter_simulator_bearer_token_link" {
  name = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_bearer_token_link"
}

data "aws_ssm_parameter" "router_api_key_arn" {
  name = "/${local.convosim_workspace_name}/api/v1/router/router_api_key_arn"
}

data "aws_ssm_parameter" "summary_bearer_token_link" {
  name = "/${local.convosim_workspace_name}/api/v1/summary/endpoint_bearer_token_link"
}

# ------------------------------------------------------------------------------
# SSM Parameters - Message Monitoring (Created by Hermes)
# ------------------------------------------------------------------------------
# These parameters are created to support the message_monitoring endpoint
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
  parameter_value       = local.enable_message_monitoring_access ? data.aws_secretsmanager_secret.message_monitoring_obo_token[0].arn : ""

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    purpose   = "message-monitoring-token-link"
  }
}

# ------------------------------------------------------------------------------
# Lambda Function - Endpoint API Router
# ------------------------------------------------------------------------------
# IMPORTANT: If you change 'environment' or 'function_name' values below,
# you must also update the corresponding default in the GitHub Actions workflow:
# .github/workflows/convosim-lambda-deploy.yml (lambda_name input)
# Format: {environment}-{function_name}
# ------------------------------------------------------------------------------
module "convosim_lambda" {
  source = "../../../modules/compute/lambda"

  # Project naming - matches wakanda: ctl-dev-us-east-1-serving_endpoint-api_router
  # Wakanda formula: ${workspace}-${service_name}-${lambda_function_name}
  # Using tfvars: workspace_name=ctl-dev, region=us-east-1
  project_name  = local.convosim_workspace_name # "ctl-dev-us-east-1"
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
        data.aws_ssm_parameter.texter_simulator_bearer_token_link.arn,
        data.aws_ssm_parameter.router_api_key_arn.arn,
        module.summary_endpoint_url.parameter_arn,
        data.aws_ssm_parameter.summary_bearer_token_link.arn,
        module.message_monitoring_endpoint_url.parameter_arn,
        module.message_monitoring_bearer_token_link.parameter_arn,
        "arn:aws:ssm:${var.aws_region}:*:parameter/${local.convosim_workspace_name}/api/*"
      ]
    },
    {
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue"
      ]
      Resource = [
        data.aws_secretsmanager_secret.obo_token.arn,
        data.aws_secretsmanager_secret.router_api_key.arn,
        data.aws_secretsmanager_secret.message_monitoring_obo_token[0].arn,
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
    module.texter_simulator_endpoint_url,
    data.aws_ssm_parameter.texter_simulator_bearer_token_link,
    data.aws_ssm_parameter.router_api_key_arn,
    module.summary_endpoint_url,
    data.aws_ssm_parameter.summary_bearer_token_link,
    module.message_monitoring_endpoint_url,
    module.message_monitoring_bearer_token_link
  ]
}

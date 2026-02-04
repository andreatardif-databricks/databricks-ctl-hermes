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
# SERVICE PRINCIPAL - TEXTER SIMULATOR (MANAGED IN STATE)
# ==============================================================================
# These resources are kept as managed resources because they exist in Terraform state
# from the initial apply attempt. Removing them would cause destruction.
# They are shared between old and new Lambdas.

# Secrets Manager secret for OBO token (already in state - must keep as managed)
module "texter_simulator_obo_token_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "${local.workspace_vars.workspace}/api/v2/texter_simulator/service-principal-token"
  secret_description = "OBO token for texter_simulator_llm_v2 serving endpoint in ${local.workspace_vars.workspace}"
  secret_value       = "placeholder" # Managed by service principal module

  recovery_window_days  = 30
  ignore_secret_changes = true # Token is managed by Databricks service principal module

  purpose_tag = "serving-endpoint-auth"
  common_tags = var.common_tags
}

# Service principal (already in state - must keep as managed)
module "texter_simulator_service_principal" {
  source = "../../../modules/databricks/service-principal"

  service_display_name  = "texter_simulator_api_router"
  workspace_name        = local.workspace_vars.workspace_name
  region                = local.workspace_vars.region
  databricks_account_id = local.workspace_vars.databricks_account_id

  add_to_pat_group           = true
  create_obo_token           = true
  obo_token_comment          = "OBO token for Lambda to access texter_simulator_llm_v2"
  obo_token_lifetime_seconds = 31536000 # 365 days

  # Store token in Secrets Manager for Lambda access
  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = module.texter_simulator_obo_token_secret.secret_arn

  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [
        data.databricks_group.data_eng.acl_principal_id
      ]
    }
  ]
}

# Grant permissions to texter_simulator_llm_v2 endpoint (already in state - must keep as managed)
module "texter_simulator_endpoint_permissions" {
  source = "../../../modules/databricks/serving-endpoint"

  # Permission-only mode (endpoint already exists)
  create_endpoint = false
  endpoint_names  = ["texter_simulator_llm_v2"]

  service_principal_id = module.texter_simulator_service_principal.application_id
  permission_level     = "CAN_QUERY"

  # Preserve existing data-science permissions
  additional_access_controls = [
    {
      group_name       = "databricks-ctl-prod-us-east-1-data-science"
      permission_level = "CAN_MANAGE"
    }
  ]
}

# ==============================================================================
# SSM PARAMETERS - TEXTER SIMULATOR ENDPOINT (MANAGED IN STATE)
# ==============================================================================
# These SSM parameters are kept as managed resources to prevent destruction

module "texter_simulator_endpoint_url" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_url"
  parameter_description = "Databricks serving endpoint URL for texter_simulator_llm_v2"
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
  parameter_value       = module.texter_simulator_obo_token_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    purpose   = "texter-simulator-token-link"
  }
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
# ROUTER API KEY (MANAGED IN STATE)
# ==============================================================================
# Router API key kept as managed resource to prevent destruction

resource "random_password" "router_api_key" {
  length  = 64
  special = true
}

module "router_api_key_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "${local.convosim_workspace_name}/api/v1/router/router_api_key"
  secret_description = "API key for authenticating requests to ConvoSim Lambda"
  secret_value       = random_password.router_api_key.result

  recovery_window_days  = 30
  ignore_secret_changes = false

  purpose_tag = "lambda-api-authentication"
  common_tags = var.common_tags
}

module "router_api_key_arn" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/${local.convosim_workspace_name}/api/v1/router/router_api_key_arn"
  parameter_description = "Secrets Manager ARN for router API key"
  parameter_type        = "String"
  parameter_value       = module.router_api_key_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    purpose   = "router-api-key-link"
  }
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
      Resource = [
        module.texter_simulator_obo_token_secret.secret_arn,
        aws_secretsmanager_secret.message_monitoring_obo_token.arn,
        module.router_api_key_secret.secret_arn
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
    module.texter_simulator_bearer_token_link,
    module.message_monitoring_endpoint_url,
    module.message_monitoring_bearer_token_link,
    module.router_api_key_arn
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
  value       = module.router_api_key_secret.secret_arn
  sensitive   = true
}

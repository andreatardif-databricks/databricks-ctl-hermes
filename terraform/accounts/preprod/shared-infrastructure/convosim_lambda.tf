# ==============================================================================
# CONVOSIM LAMBDA - ENDPOINT API ROUTER
# ==============================================================================
# Business logic Lambda for ConvoSim (texter_simulator) serving endpoints.
# Provides reverse proxy with authentication and request transformation.
#
# This Lambda connects to Databricks serving endpoints in:
# - ctl-dev workspace: texter_simulator_llm_v2, summary
# - ctl-datascience workspace: message_monitoring_llm
#
# Related: docs/mlops/conversation-simulator-api-gateway-architecture.md
# ==============================================================================

# ------------------------------------------------------------------------------
# DATABRICKS PROVIDERS
# ------------------------------------------------------------------------------
# Provider aliases for connecting to different Databricks workspaces.
# Credentials are read from bootstrap secrets in preprod AWS account.

provider "databricks" {
  alias = "ctl_dev"
  host  = jsondecode(data.aws_secretsmanager_secret_version.ctl_dev_workspace_config.secret_string).workspace_host
  token = jsondecode(data.aws_secretsmanager_secret_version.ctl_dev_workspace_config.secret_string).workspace_token
}

provider "databricks" {
  alias = "ctl_datascience"
  host  = jsondecode(data.aws_secretsmanager_secret_version.ctl_datascience_workspace_config.secret_string).workspace_host
  token = jsondecode(data.aws_secretsmanager_secret_version.ctl_datascience_workspace_config.secret_string).workspace_token
}

# ------------------------------------------------------------------------------
# LOCALS
# ------------------------------------------------------------------------------

locals {
  # Lambda configuration - derived from terraform.tfvars
  convosim_workspace = var.workspace_name # Databricks workspace name (e.g., "ctl-dev")

  # Databricks endpoint URLs
  texter_simulator_endpoint_url   = "https://dbc-e9387fef-8cf9.cloud.databricks.com/serving-endpoints/texter_simulator_llm_v2/invocations"
  summary_endpoint_url            = "https://dbc-e9387fef-8cf9.cloud.databricks.com/serving-endpoints/summary/invocations"
  message_monitoring_endpoint_url = "https://dbc-6dca8e8f-4084.cloud.databricks.com/serving-endpoints/message_monitoring_llm/invocations"
}

# ------------------------------------------------------------------------------
# DATA SOURCES - BOOTSTRAP SECRETS (Databricks Workspace Credentials)
# ------------------------------------------------------------------------------
# These secrets are created by terraform/bootstrap/preprod and populated manually.

data "aws_secretsmanager_secret" "ctl_dev_workspace_config" {
  name = "databricks/workspace-tf-tokens/ctl-dev-us-east-1"
}

data "aws_secretsmanager_secret_version" "ctl_dev_workspace_config" {
  secret_id = data.aws_secretsmanager_secret.ctl_dev_workspace_config.id
}

data "aws_secretsmanager_secret" "ctl_datascience_workspace_config" {
  name = "databricks/workspace-tf-tokens/ctl-datascience-us-east-1"
}

data "aws_secretsmanager_secret_version" "ctl_datascience_workspace_config" {
  secret_id = data.aws_secretsmanager_secret.ctl_datascience_workspace_config.id
}

# ------------------------------------------------------------------------------
# DATA SOURCES - DATABRICKS GROUPS (for access control)
# ------------------------------------------------------------------------------

data "databricks_group" "ctl_dev_data_eng" {
  provider     = databricks.ctl_dev
  display_name = "databricks-ctl-dev-us-east-1-data-eng"
}

data "databricks_group" "ctl_datascience_data_eng" {
  provider     = databricks.ctl_datascience
  display_name = "databricks-ctl-datascience-us-east-1-data-eng"
}

# ==============================================================================
# CTL-DEV WORKSPACE RESOURCES
# ==============================================================================

# ------------------------------------------------------------------------------
# OBO Token Secret - ctl-dev
# ------------------------------------------------------------------------------

module "ctl_dev_obo_token_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name           = "/databricks/${local.convosim_workspace}/serving-endpoint/texter_simulator/service_principal_obo_token"
  secret_description    = "OBO token for preprod api-router to access ctl-dev serving endpoints (texter_simulator, summary)"
  secret_value          = "{}"
  ignore_secret_changes = true
  purpose_tag           = "convosim-lambda-endpoint-access"

  common_tags = merge(var.common_tags, {
    Workspace = "ctl-dev"
    Component = "convosim-lambda"
  })
}

# ------------------------------------------------------------------------------
# Service Principal - ctl-dev
# ------------------------------------------------------------------------------

module "ctl_dev_service_principal" {
  source = "../../../modules/databricks/service-principal"

  providers = {
    databricks = databricks.ctl_dev
  }

  service_display_name = "preprod-api-router"
  workspace_name       = "ctl-dev"
  region               = "us-east-1"
  allow_cluster_create = false

  add_to_pat_group           = true
  create_obo_token           = true
  obo_token_comment          = "Preprod ConvoSim Lambda API Router access for ctl-dev serving endpoints"
  obo_token_lifetime_seconds = 31536000 # 1 year

  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = module.ctl_dev_obo_token_secret.secret_arn

  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [data.databricks_group.ctl_dev_data_eng.acl_principal_id]
    }
  ]
}

# ------------------------------------------------------------------------------
# Endpoint Permissions - ctl-dev
# ------------------------------------------------------------------------------

module "ctl_dev_endpoint_permissions" {
  source = "../../../modules/databricks/serving-endpoint"

  providers = {
    databricks = databricks.ctl_dev
  }

  endpoint_names       = ["texter_simulator_llm_v2", "summary"]
  service_principal_id = module.ctl_dev_service_principal.application_id
  permission_level     = "CAN_QUERY"
}

# ==============================================================================
# CTL-DATASCIENCE WORKSPACE RESOURCES
# ==============================================================================

# ------------------------------------------------------------------------------
# OBO Token Secret - ctl-datascience
# ------------------------------------------------------------------------------

module "ctl_datascience_obo_token_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name           = "/databricks/${local.convosim_workspace}/serving-endpoint/message_monitoring_llm/service_principal_obo_token"
  secret_description    = "OBO token for preprod api-router to access ctl-datascience serving endpoints (message_monitoring_llm)"
  secret_value          = "{}"
  ignore_secret_changes = true
  purpose_tag           = "convosim-lambda-endpoint-access"

  common_tags = merge(var.common_tags, {
    Workspace = "ctl-datascience"
    Component = "convosim-lambda"
  })
}

# ------------------------------------------------------------------------------
# Service Principal - ctl-datascience
# ------------------------------------------------------------------------------

module "ctl_datascience_service_principal" {
  source = "../../../modules/databricks/service-principal"

  providers = {
    databricks = databricks.ctl_datascience
  }

  service_display_name = "preprod-api-router"
  workspace_name       = "ctl-datascience"
  region               = "us-east-1"
  allow_cluster_create = false

  add_to_pat_group           = true
  create_obo_token           = true
  obo_token_comment          = "Preprod ConvoSim Lambda API Router access for ctl-datascience serving endpoints"
  obo_token_lifetime_seconds = 31536000 # 1 year

  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = module.ctl_datascience_obo_token_secret.secret_arn

  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [data.databricks_group.ctl_datascience_data_eng.acl_principal_id]
    }
  ]
}

# ------------------------------------------------------------------------------
# Endpoint Permissions - ctl-datascience
# ------------------------------------------------------------------------------

module "ctl_datascience_endpoint_permissions" {
  source = "../../../modules/databricks/serving-endpoint"

  providers = {
    databricks = databricks.ctl_datascience
  }

  endpoint_names       = ["message_monitoring_llm"]
  service_principal_id = module.ctl_datascience_service_principal.application_id
  permission_level     = "CAN_QUERY"
}

# ==============================================================================
# SSM PARAMETERS
# ==============================================================================

# ------------------------------------------------------------------------------
# texter_simulator endpoint configuration
# ------------------------------------------------------------------------------

module "texter_simulator_endpoint_url" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/texter_simulator/endpoint_url"
  parameter_description = "Databricks serving endpoint URL for texter_simulator_llm_v2"
  parameter_type        = "String"
  parameter_value       = local.texter_simulator_endpoint_url

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    workspace = "ctl-dev"
    endpoint  = "texter_simulator"
  }
}

module "texter_simulator_bearer_token_arn" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/texter_simulator/endpoint_bearer_token_arn"
  parameter_description = "Secrets Manager ARN for texter_simulator OBO token"
  parameter_type        = "String"
  parameter_value       = module.ctl_dev_obo_token_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    workspace = "ctl-dev"
    endpoint  = "texter_simulator"
  }
}

# ------------------------------------------------------------------------------
# summary endpoint configuration
# ------------------------------------------------------------------------------

module "summary_endpoint_url" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/summary/endpoint_url"
  parameter_description = "Databricks serving endpoint URL for summary"
  parameter_type        = "String"
  parameter_value       = local.summary_endpoint_url

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    workspace = "ctl-dev"
    endpoint  = "summary"
  }
}

module "summary_bearer_token_arn" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/summary/endpoint_bearer_token_arn"
  parameter_description = "Secrets Manager ARN for summary OBO token"
  parameter_type        = "String"
  parameter_value       = module.ctl_dev_obo_token_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    workspace = "ctl-dev"
    endpoint  = "summary"
  }
}

# ------------------------------------------------------------------------------
# message_monitoring endpoint configuration
# ------------------------------------------------------------------------------

module "message_monitoring_endpoint_url" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/message_monitoring_llm/endpoint_url"
  parameter_description = "Databricks serving endpoint URL for message_monitoring_llm"
  parameter_type        = "String"
  parameter_value       = local.message_monitoring_endpoint_url

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    workspace = "ctl-datascience"
    endpoint  = "message_monitoring_llm"
  }
}

module "message_monitoring_bearer_token_arn" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/message_monitoring_llm/endpoint_bearer_token_arn"
  parameter_description = "Secrets Manager ARN for message_monitoring OBO token"
  parameter_type        = "String"
  parameter_value       = module.ctl_datascience_obo_token_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    workspace = "ctl-datascience"
    endpoint  = "message_monitoring_llm"
  }
}

# ------------------------------------------------------------------------------
# Router API Key (uses same OBO token as texter_simulator)
# ------------------------------------------------------------------------------

module "router_api_key_arn" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/convosim/lambda/router_api_key_arn"
  parameter_description = "Secrets Manager ARN for router API key (uses ctl-dev OBO token)"
  parameter_type        = "String"
  parameter_value       = module.ctl_dev_obo_token_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    component = "convosim-lambda"
    purpose   = "authentication"
  }
}

# ==============================================================================
# LAMBDA FUNCTION
# ==============================================================================

module "convosim_lambda" {
  source = "../../../modules/compute/lambda"

  project_name  = local.convosim_workspace
  environment   = "convosim"
  function_name = "api-router"

  package_type = "Zip"
  source_dir   = "${path.module}/../../../../lambdas/endpoint_api_preprod"
  handler      = "router.main"
  runtime      = "python3.12"

  lambda_timeout     = 800
  lambda_memory_size = 512

  lambda_environment_variables = {
    WORKSPACE = local.convosim_workspace
  }

  create_function_url = true
  function_url_cors_config = {
    allow_credentials = true
    allow_origins     = ["*"]
    allow_methods     = ["POST", "GET"]
    allow_headers     = ["*"]
  }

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
        module.texter_simulator_bearer_token_arn.parameter_arn,
        module.summary_endpoint_url.parameter_arn,
        module.summary_bearer_token_arn.parameter_arn,
        module.message_monitoring_endpoint_url.parameter_arn,
        module.message_monitoring_bearer_token_arn.parameter_arn,
        module.router_api_key_arn.parameter_arn,
        "arn:aws:ssm:${var.aws_region}:*:parameter/databricks/${local.convosim_workspace}/*",
        "arn:aws:ssm:${var.aws_region}:*:parameter/convosim/lambda/*"
      ]
    },
    {
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue"
      ]
      Resource = [
        module.ctl_dev_obo_token_secret.secret_arn,
        module.ctl_datascience_obo_token_secret.secret_arn
      ]
    }
  ]

  aws_region = var.aws_region
  common_tags = merge(var.common_tags, {
    service_group   = "convosim"
    service_name    = "api_router"
    service_version = "v1"
    component       = "convosim-lambda"
  })

  depends_on = [
    module.texter_simulator_endpoint_url,
    module.texter_simulator_bearer_token_arn,
    module.summary_endpoint_url,
    module.summary_bearer_token_arn,
    module.message_monitoring_endpoint_url,
    module.message_monitoring_bearer_token_arn,
    module.router_api_key_arn
  ]
}

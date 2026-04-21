# ==============================================================================
# CONVOSIM LAMBDA - ENDPOINT API ROUTER (prod)
# ==============================================================================
# Business logic Lambda for ConvoSim serving endpoints.
# Provides reverse proxy with authentication and request transformation.
#
# This Lambda connects to Databricks serving endpoints in ctl-prod workspace:
# - texter_simulator, summary, message_monitoring_llm
#
# Related: docs/mlops/conversation-simulator-api-gateway-architecture.md
# ==============================================================================

# ------------------------------------------------------------------------------
# DATABRICKS PROVIDERS
# ------------------------------------------------------------------------------

provider "databricks" {
  alias = "ctl_prod"
  host  = jsondecode(data.aws_secretsmanager_secret_version.ctl_prod_workspace_config.secret_string).workspace_host
  token = jsondecode(data.aws_secretsmanager_secret_version.ctl_prod_workspace_config.secret_string).workspace_token
}

# ------------------------------------------------------------------------------
# LOCALS
# ------------------------------------------------------------------------------

locals {
  convosim_workspace_name = "${var.workspace_name}-${var.aws_region}" # e.g., "ctl-prod-us-east-1"
  convosim_workspace      = var.workspace_name                        # e.g., "ctl-prod"

  # Databricks endpoint URLs — ctl-prod workspace.
  # texter_simulator migrated from the provisioned-throughput texter_simulator_llm_v2
  # endpoint to the pay-per-token databricks-meta-llama-3-3-70b-instruct endpoint (DATA-1976).
  texter_simulator_endpoint_url   = "https://dbc-4c23fcf2-fac4.cloud.databricks.com/serving-endpoints/databricks-meta-llama-3-3-70b-instruct/invocations"
  summary_endpoint_url            = "https://dbc-4c23fcf2-fac4.cloud.databricks.com/serving-endpoints/databricks-claude-haiku-4-5/invocations"
  message_monitoring_endpoint_url = "https://dbc-4c23fcf2-fac4.cloud.databricks.com/serving-endpoints/message_monitoring_llm/invocations"
}

# ------------------------------------------------------------------------------
# DATA SOURCES - BOOTSTRAP SECRETS (Databricks Workspace Credentials)
# ------------------------------------------------------------------------------
# These secrets are created by terraform/bootstrap/prod and populated manually.

data "aws_secretsmanager_secret" "ctl_prod_workspace_config" {
  name = "databricks/workspace-tf-tokens/ctl-prod-us-east-1"
}

data "aws_secretsmanager_secret_version" "ctl_prod_workspace_config" {
  secret_id = data.aws_secretsmanager_secret.ctl_prod_workspace_config.id
}

# ------------------------------------------------------------------------------
# DATA SOURCES - DATABRICKS GROUPS (for access control)
# ------------------------------------------------------------------------------

data "databricks_group" "ctl_prod_data_eng" {
  provider     = databricks.ctl_prod
  display_name = "databricks-ctl-prod-us-east-1-data-eng"
}

# ==============================================================================
# CTL-PROD WORKSPACE RESOURCES
# ==============================================================================

# ------------------------------------------------------------------------------
# OBO Token Secret - ctl-prod
# ------------------------------------------------------------------------------

module "ctl_prod_obo_token_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name           = "/databricks/${local.convosim_workspace}/serving-endpoint/texter_simulator/service_principal_obo_token"
  secret_description    = "OBO token for prod api-router to access ctl-prod serving endpoints"
  secret_value          = "{}"
  ignore_secret_changes = true
  purpose_tag           = "convosim-lambda-endpoint-access"

  common_tags = merge(var.common_tags, {
    DatabricksWorkspace = "ctl-prod"
    Component           = "convosim-lambda"
  })
}

# ------------------------------------------------------------------------------
# Service Principal - ctl-prod
# ------------------------------------------------------------------------------
# Single SP for the prod Lambda to access all ctl-prod serving endpoints.
# One SP per application (ConvoSim Lambda) — not per endpoint.

module "ctl_prod_service_principal" {
  source = "../../../modules/databricks/service-principal"

  providers = {
    databricks = databricks.ctl_prod
  }

  service_display_name = "${var.aws_region}-prod-api-router"
  workspace_name       = local.convosim_workspace
  region               = var.aws_region
  allow_cluster_create = false

  add_to_pat_group           = true
  create_obo_token           = true
  obo_token_comment          = "Prod ConvoSim Lambda API Router access for ctl-prod serving endpoints"
  obo_token_lifetime_seconds = 31536000 # 1 year

  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = module.ctl_prod_obo_token_secret.secret_arn

  grant_current_user_user_role = false

  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [
        data.databricks_group.ctl_prod_data_eng.acl_principal_id,
      ]
    }
  ]
}

# ------------------------------------------------------------------------------
# OAuth M2M Credentials Secret - ctl-prod (DATA-2085)
# ------------------------------------------------------------------------------
# Parallel secret for the OAuth M2M migration. Populated by the
# ctl_prod_service_principal_oauth module below with JSON payload:
# {workspace_host, application_id, client_id, client_secret}.

module "ctl_prod_oauth_m2m_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name           = "/databricks/${local.convosim_workspace}/serving-endpoint/texter_simulator/service_principal_oauth_credentials"
  secret_description    = "OAuth M2M credentials for prod api-router to access ctl-prod serving endpoints"
  secret_value          = "{}"
  ignore_secret_changes = true
  purpose_tag           = "convosim-lambda-endpoint-access"

  common_tags = merge(var.common_tags, {
    DatabricksWorkspace = "ctl-prod"
    Component           = "convosim-lambda"
  })
}

# ------------------------------------------------------------------------------
# Service Principal (OAuth M2M) - ctl-prod (DATA-2085)
# ------------------------------------------------------------------------------
# Parallel SP to ctl_prod_service_principal, used during the OBO → OAuth M2M
# migration. Decommissioned alongside its OBO counterpart in DATA-2088 once
# the prod Lambda alias is stable on the OAuth version.

module "ctl_prod_service_principal_oauth" {
  source = "../../../modules/databricks/service-principal"

  providers = {
    databricks = databricks.ctl_prod
  }

  auth_method          = "oauth_m2m"
  workspace_host       = jsondecode(data.aws_secretsmanager_secret_version.ctl_prod_workspace_config.secret_string).workspace_host
  service_display_name = "${var.aws_region}-prod-api-router-oauth"
  workspace_name       = local.convosim_workspace
  region               = var.aws_region
  allow_cluster_create = false

  add_to_pat_group = false
  create_obo_token = false

  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = module.ctl_prod_oauth_m2m_secret.secret_arn

  grant_current_user_user_role = false

  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [
        data.databricks_group.ctl_prod_data_eng.acl_principal_id,
      ]
    }
  ]
}

# ------------------------------------------------------------------------------
# Group Membership - Prod SP → convosim-endpoint-consumers (ctl-prod)
# ------------------------------------------------------------------------------
# Instead of managing databricks_permissions (authoritative) from this state,
# we add prod's SP to the group managed by ctl-prod state. This avoids
# cross-state permission conflicts. See DATA-1940.

data "databricks_group" "ctl_prod_convosim_endpoint_consumers" {
  provider     = databricks.ctl_prod
  display_name = "convosim-endpoint-consumers"
}

resource "databricks_group_member" "prod_sp_endpoint_access" {
  provider  = databricks.ctl_prod
  group_id  = data.databricks_group.ctl_prod_convosim_endpoint_consumers.id
  member_id = module.ctl_prod_service_principal.service_principal_id
}

resource "databricks_group_member" "prod_sp_oauth_endpoint_access" {
  provider  = databricks.ctl_prod
  group_id  = data.databricks_group.ctl_prod_convosim_endpoint_consumers.id
  member_id = module.ctl_prod_service_principal_oauth.service_principal_id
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
  parameter_description = "Databricks serving endpoint URL for texter_simulator"
  parameter_type        = "String"
  parameter_value       = local.texter_simulator_endpoint_url

  common_tags = var.common_tags
  parameter_tags = {
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-prod"
    EndpointName        = "texter_simulator"
  }
}

module "texter_simulator_bearer_token_arn" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/texter_simulator/endpoint_bearer_token_arn"
  parameter_description = "Secrets Manager ARN for texter_simulator OBO token"
  parameter_type        = "String"
  parameter_value       = module.ctl_prod_obo_token_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-prod"
    EndpointName        = "texter_simulator"
  }
}

module "texter_simulator_bearer_token_arn_oauth" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/texter_simulator/endpoint_bearer_token_arn_oauth"
  parameter_description = "Secrets Manager ARN for texter_simulator OAuth M2M credentials"
  parameter_type        = "String"
  parameter_value       = module.ctl_prod_oauth_m2m_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-prod"
    EndpointName        = "texter_simulator"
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
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-prod"
    EndpointName        = "summary"
  }
}

module "summary_bearer_token_arn" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/summary/endpoint_bearer_token_arn"
  parameter_description = "Secrets Manager ARN for summary OBO token"
  parameter_type        = "String"
  parameter_value       = module.ctl_prod_obo_token_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-prod"
    EndpointName        = "summary"
  }
}

module "summary_bearer_token_arn_oauth" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/summary/endpoint_bearer_token_arn_oauth"
  parameter_description = "Secrets Manager ARN for summary OAuth M2M credentials"
  parameter_type        = "String"
  parameter_value       = module.ctl_prod_oauth_m2m_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-prod"
    EndpointName        = "summary"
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
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-prod"
    EndpointName        = "message_monitoring_llm"
  }
}

module "message_monitoring_bearer_token_arn" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/message_monitoring_llm/endpoint_bearer_token_arn"
  parameter_description = "Secrets Manager ARN for message_monitoring OBO token"
  parameter_type        = "String"
  parameter_value       = module.ctl_prod_obo_token_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-prod"
    EndpointName        = "message_monitoring_llm"
  }
}

module "message_monitoring_bearer_token_arn_oauth" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/message_monitoring_llm/endpoint_bearer_token_arn_oauth"
  parameter_description = "Secrets Manager ARN for message_monitoring OAuth M2M credentials"
  parameter_type        = "String"
  parameter_value       = module.ctl_prod_oauth_m2m_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-prod"
    EndpointName        = "message_monitoring_llm"
  }
}

# ==============================================================================
# LAMBDA FUNCTION
# ==============================================================================

module "convosim_lambda" {
  source = "../../../modules/compute/lambda"

  project_name  = local.convosim_workspace_name
  environment   = "serving_endpoint"
  function_name = "api_router"

  package_type = "Zip"
  handler      = "router_v2.main"
  runtime      = "python3.12"

  lambda_timeout     = 800
  lambda_memory_size = 512

  lambda_environment_variables = {
    WORKSPACE = local.convosim_workspace
  }

  create_function_url = false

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
        module.texter_simulator_bearer_token_arn_oauth.parameter_arn,
        module.summary_endpoint_url.parameter_arn,
        module.summary_bearer_token_arn.parameter_arn,
        module.summary_bearer_token_arn_oauth.parameter_arn,
        module.message_monitoring_endpoint_url.parameter_arn,
        module.message_monitoring_bearer_token_arn.parameter_arn,
        module.message_monitoring_bearer_token_arn_oauth.parameter_arn,
        "arn:aws:ssm:${var.aws_region}:*:parameter/databricks/${local.convosim_workspace}/*"
      ]
    },
    {
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue"
      ]
      Resource = [
        module.ctl_prod_obo_token_secret.secret_arn,
        module.ctl_prod_oauth_m2m_secret.secret_arn
      ]
    }
  ]

  aws_region = var.aws_region
  common_tags = merge(var.common_tags, {
    ServiceGroup   = "convosim"
    ServiceName    = "api_router"
    ServiceVersion = "v1"
    Component      = "convosim-lambda"
  })

  depends_on = [
    module.texter_simulator_endpoint_url,
    module.texter_simulator_bearer_token_arn,
    module.texter_simulator_bearer_token_arn_oauth,
    module.summary_endpoint_url,
    module.summary_bearer_token_arn,
    module.summary_bearer_token_arn_oauth,
    module.message_monitoring_endpoint_url,
    module.message_monitoring_bearer_token_arn,
    module.message_monitoring_bearer_token_arn_oauth
  ]
}

# ==============================================================================
# LAMBDA ALIAS — "live" (deploy/release decoupling, DATA-1913)
# ==============================================================================
# API Gateway points to this alias instead of $LATEST. CI switches the alias
# target via `aws lambda update-alias` in the release workflow, decoupling
# deploy (code upload + version publish) from release (alias switch).
#
# Initially points to $LATEST. After the first versioned deploy + release,
# it will point to a numbered version (e.g., 42).
#
# lifecycle.ignore_changes prevents Terraform from reverting alias target
# changes made by CI — Terraform owns the alias resource, CI owns the pointer.

resource "aws_lambda_alias" "live" {
  name             = "live"
  function_name    = module.convosim_lambda.lambda_function_name
  function_version = "$LATEST"

  lifecycle {
    ignore_changes = [function_version]
  }
}

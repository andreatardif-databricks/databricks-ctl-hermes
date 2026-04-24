# ==============================================================================
# CONVOSIM LAMBDA - ENDPOINT API ROUTER
# ==============================================================================
# Business logic Lambda for ConvoSim (texter_simulator) serving endpoints.
# Provides reverse proxy with authentication and request transformation.
#
# This Lambda connects to Databricks serving endpoints in:
# - ctl-dev workspace: texter_simulator, summary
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

# ------------------------------------------------------------------------------
# LOCALS
# ------------------------------------------------------------------------------

locals {
  # Lambda configuration - derived from terraform.tfvars
  convosim_workspace_name = "${var.workspace_name}-${var.aws_region}" # e.g., "ctl-dev-us-east-1"
  convosim_workspace      = var.workspace_name                        # e.g., "ctl-dev"

  # Databricks endpoint URLs.
  # texter_simulator migrated from the provisioned-throughput texter_simulator_llm_v2
  # endpoint to the pay-per-token databricks-meta-llama-3-3-70b-instruct endpoint (DATA-1970).
  texter_simulator_endpoint_url   = "https://dbc-e9387fef-8cf9.cloud.databricks.com/serving-endpoints/databricks-meta-llama-3-3-70b-instruct/invocations"
  summary_endpoint_url            = "https://dbc-e9387fef-8cf9.cloud.databricks.com/serving-endpoints/databricks-claude-haiku-4-5/invocations"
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

# ------------------------------------------------------------------------------
# DATA SOURCES - DATABRICKS GROUPS (for access control)
# ------------------------------------------------------------------------------

data "databricks_group" "ctl_dev_data_eng" {
  provider     = databricks.ctl_dev
  display_name = "databricks-ctl-dev-us-east-1-data-eng"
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
    DatabricksWorkspace = "ctl-dev"
    Component           = "convosim-lambda"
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

  service_display_name = "${var.aws_region}-preprod-api-router"
  workspace_name       = local.convosim_workspace
  region               = var.aws_region
  allow_cluster_create = false

  add_to_pat_group           = true
  create_obo_token           = true
  obo_token_comment          = "Preprod ConvoSim Lambda API Router access for ctl-dev serving endpoints"
  obo_token_lifetime_seconds = 31536000 # 1 year

  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = module.ctl_dev_obo_token_secret.secret_arn

  grant_current_user_user_role = false

  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [
        data.databricks_group.ctl_dev_data_eng.acl_principal_id,
        "users/apasha@crisistextline.org",
      ]
    }
  ]
}

# ------------------------------------------------------------------------------
# OAuth M2M Credentials Secret - ctl-dev (DATA-2085)
# ------------------------------------------------------------------------------
# Parallel secret for the OAuth M2M migration. Populated by the
# ctl_dev_service_principal_oauth module below with JSON payload:
# {workspace_host, application_id, client_id, client_secret}.

module "ctl_dev_oauth_m2m_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name           = "/databricks/${local.convosim_workspace}/serving-endpoint/texter_simulator/service_principal_oauth_credentials"
  secret_description    = "OAuth M2M credentials for preprod api-router to access ctl-dev serving endpoints (texter_simulator, summary)"
  secret_value          = "{}"
  ignore_secret_changes = true
  purpose_tag           = "convosim-lambda-endpoint-access"

  common_tags = merge(var.common_tags, {
    DatabricksWorkspace = "ctl-dev"
    Component           = "convosim-lambda"
  })
}

# ------------------------------------------------------------------------------
# Service Principal (OAuth M2M) - ctl-dev (DATA-2085)
# ------------------------------------------------------------------------------
# Parallel SP to ctl_dev_service_principal, used during the OBO → OAuth M2M
# migration. Decommissioned alongside its OBO counterpart in DATA-2088 once
# the Lambda is fully cut over.

module "ctl_dev_service_principal_oauth" {
  source = "../../../modules/databricks/service-principal"

  providers = {
    databricks = databricks.ctl_dev
  }

  auth_method          = "oauth_m2m"
  workspace_host       = jsondecode(data.aws_secretsmanager_secret_version.ctl_dev_workspace_config.secret_string).workspace_host
  service_display_name = "${var.aws_region}-preprod-api-router-oauth"
  workspace_name       = local.convosim_workspace
  region               = var.aws_region
  allow_cluster_create = false

  add_to_pat_group = false
  create_obo_token = false

  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = module.ctl_dev_oauth_m2m_secret.secret_arn

  grant_current_user_user_role = false

  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [
        data.databricks_group.ctl_dev_data_eng.acl_principal_id,
        "users/apasha@crisistextline.org",
      ]
    }
  ]
}

# ==============================================================================
# CTL-DATASCIENCE WORKSPACE RESOURCES
# ==============================================================================
# SECURITY NOTE: Unlike ctl-dev, we do NOT configure a Databricks provider or
# create service principal resources for ctl-datascience from this preprod account.
#
# Reason: The ctl-datascience workspace has access to production data. Using
# workspace-level credentials (as required for provider configuration) would grant
# broader access than needed and introduce security concerns. From preprod, the
# Lambda should only access dev data.
#
# Approach: Placeholder secrets live here; the service principals (OBO and the
# parallel OAuth M2M SP from DATA-2085) are created in the ctl-databricks AWS
# account by terraform/accounts/ctl-databricks/ctl-datascience, and their
# credentials are manually copied into these placeholders by a team member
# with access to both accounts.
# ==============================================================================

# ------------------------------------------------------------------------------
# OBO Token Secret - ctl-datascience (placeholder, manually populated)
# ------------------------------------------------------------------------------

module "ctl_datascience_obo_token_secret" {
  source = "../../../modules/aws-secret-manager"

  # TODO: Hardcoded to ctl-datascience because message_monitoring_llm currently
  # lives there. A decision is pending on the permanent workspace (ctl-dev vs
  # ctl-datascience) due to security considerations.
  #   - If ctl-datascience: create a proper service principal + OBO token here
  #     (instead of the current placeholder secret with manual population).
  #   - If ctl-dev: remove this secret and grant the ctl-dev service principal
  #     CAN_QUERY on the new serving endpoint.
  secret_name           = "/databricks/ctl-datascience/serving-endpoint/message_monitoring_llm/service_principal_obo_token"
  secret_description    = "OBO token for preprod api-router to access ctl-datascience serving endpoints (message_monitoring_llm)"
  secret_value          = "{}"
  ignore_secret_changes = true
  purpose_tag           = "convosim-lambda-endpoint-access"

  common_tags = merge(var.common_tags, {
    DatabricksWorkspace = "ctl-datascience"
    Component           = "convosim-lambda"
  })
}

# ------------------------------------------------------------------------------
# OAuth M2M Credentials Secret - ctl-datascience (DATA-2085)
# ------------------------------------------------------------------------------
# Placeholder for the OAuth M2M JSON payload
# {workspace_host, application_id, client_id, client_secret} minted by the
# api-router-oauth SP in terraform/accounts/ctl-databricks/ctl-datascience.
# Populated manually (one-time copy from that account's secret) since preprod
# has no Databricks provider for ctl-datascience.

module "ctl_datascience_oauth_m2m_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name           = "/databricks/ctl-datascience/serving-endpoint/message_monitoring_llm/service_principal_oauth_credentials"
  secret_description    = "OAuth M2M credentials for preprod api-router to access ctl-datascience serving endpoints (message_monitoring_llm). Populated manually from ctl-databricks AWS account."
  secret_value          = "{}"
  ignore_secret_changes = true
  purpose_tag           = "convosim-lambda-endpoint-access"

  common_tags = merge(var.common_tags, {
    DatabricksWorkspace = "ctl-datascience"
    Component           = "convosim-lambda"
  })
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
    DatabricksWorkspace = "ctl-dev"
    EndpointName        = "texter_simulator"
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
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-dev"
    EndpointName        = "texter_simulator"
  }
}

module "texter_simulator_bearer_token_arn_oauth" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/texter_simulator/endpoint_bearer_token_arn_oauth"
  parameter_description = "Secrets Manager ARN for texter_simulator OAuth M2M credentials"
  parameter_type        = "String"
  parameter_value       = module.ctl_dev_oauth_m2m_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-dev"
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
    DatabricksWorkspace = "ctl-dev"
    EndpointName        = "summary"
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
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-dev"
    EndpointName        = "summary"
  }
}

module "summary_bearer_token_arn_oauth" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/summary/endpoint_bearer_token_arn_oauth"
  parameter_description = "Secrets Manager ARN for summary OAuth M2M credentials"
  parameter_type        = "String"
  parameter_value       = module.ctl_dev_oauth_m2m_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-dev"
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
    DatabricksWorkspace = "ctl-datascience"
    EndpointName        = "message_monitoring_llm"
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
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-datascience"
    EndpointName        = "message_monitoring_llm"
  }
}

module "message_monitoring_bearer_token_arn_oauth" {
  source = "../../../modules/aws-ssm-parameter"

  parameter_name        = "/databricks/${local.convosim_workspace}/serving-endpoint/message_monitoring_llm/endpoint_bearer_token_arn_oauth"
  parameter_description = "Secrets Manager ARN for message_monitoring OAuth M2M credentials"
  parameter_type        = "String"
  parameter_value       = module.ctl_datascience_oauth_m2m_secret.secret_arn

  common_tags = var.common_tags
  parameter_tags = {
    Component           = "convosim-lambda"
    DatabricksWorkspace = "ctl-datascience"
    EndpointName        = "message_monitoring_llm"
  }
}

# ==============================================================================
# LAMBDA FUNCTION
# ==============================================================================
# NOTE: Module includes both lambda:InvokeFunctionUrl and lambda:InvokeFunction
# permissions for AuthType NONE function URLs (required to avoid 403 Forbidden).
# See: https://docs.aws.amazon.com/lambda/latest/dg/urls-auth.html#urls-auth-none

module "convosim_lambda" {
  source = "../../../modules/compute/lambda"

  project_name  = local.convosim_workspace_name
  environment   = "serving_endpoint"
  function_name = "api_router"

  # Lambda configuration - Zip deployment (code deployed via GitHub Actions)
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
        module.ctl_dev_obo_token_secret.secret_arn,
        module.ctl_dev_oauth_m2m_secret.secret_arn,
        module.ctl_datascience_obo_token_secret.secret_arn,
        module.ctl_datascience_oauth_m2m_secret.secret_arn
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

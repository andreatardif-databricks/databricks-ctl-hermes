# ==============================================================================
# CONVOSIM LAMBDA - ENDPOINT API ROUTER (CTL-PROD)
# ==============================================================================
# Business logic Lambda for ConvoSim serving endpoints in production.
# Provides reverse proxy with guardrails, authentication, and request transformation.
#
# Related: docs/mlops/business-logic-lambda-architecture.md
#
# COEXISTENCE NOTE:
# The existing Wakanda Lambda (ctl-prod-serving_endpoint-api_router) reads
# Wakanda-managed SSM params at runtime to discover endpoint URLs and secret ARNs.
# We reference those SSM params and secrets as DATA SOURCES (read-only) to avoid
# overwriting them and breaking the old Lambda. This follows the same pattern
# used in ctl-dev (see terraform/accounts/ctl-databricks/ctl-dev/convosim_lambda.tf).
#
# Once Wakanda's Lambda is decommissioned, we can convert these to managed resources.
# ==============================================================================

locals {
  # Lambda configuration - derived from workspace vars
  convosim_workspace_name = "${var.workspace}-${var.region}" # "ctl-prod-us-east-1"
  convosim_workspace      = var.workspace                    # "ctl-prod"
}

# ==============================================================================
# SERVICE PRINCIPAL - TEXTER SIMULATOR
# ==============================================================================
# Creates hermes's own service principal for texter_simulator_llm_v2 endpoint.
# This SP is separate from Wakanda's conversation-simulator-llm-v2 SP.
# Both coexist on the endpoint with CAN_QUERY permissions.

module "texter_simulator_obo_token_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "${var.workspace}/api/v2/texter_simulator/service-principal-token"
  secret_description = "OBO token for texter_simulator_llm_v2 serving endpoint in ${var.workspace}"
  secret_value       = "placeholder" # Will be updated by service principal module

  recovery_window_days  = 30
  ignore_secret_changes = true # Token is managed by Databricks service principal module

  purpose_tag = "serving-endpoint-auth"
  common_tags = var.common_tags
}

module "texter_simulator_service_principal" {
  source = "../../../modules/databricks/service-principal"

  service_display_name  = "${var.region}-texter_simulator_api_router"
  workspace_name        = var.workspace
  region                = var.region
  databricks_account_id = var.databricks_account_id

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

# ==============================================================================
# SSM PARAMETER - texter_simulator endpoint URL (Hermes-managed, DATA-1976)
# ==============================================================================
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

# ==============================================================================
# SSM PARAMETER - summary endpoint URL (Hermes-managed, DATA-1976)
# ==============================================================================
# Migrated from Wakanda to Hermes alongside texter_simulator. Wakanda's value
# was stale (pointed at texter_simulator_llm_v2); the import + apply corrects
# it to databricks-claude-haiku-4-5. Same dual-ownership note applies: Wakanda's
# state still has this entry but is no longer applied.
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

# ==============================================================================
# DATA SOURCES - WAKANDA-MANAGED SSM PARAMETERS (READ-ONLY)
# ==============================================================================
# These SSM parameters are still managed by Wakanda's Terragrunt configuration.
# The old Lambda reads them at runtime to discover the bearer token link and
# router API key. We reference them as data sources to avoid overwriting
# Wakanda's values; their migration is Phase 3 (DATA-1978) work.
#
# Wakanda source: provisioning/workspaces/ctl-prod/serving-endpoint/endpoint-api/parameters/

data "aws_ssm_parameter" "texter_simulator_bearer_token_link" {
  name = "/${local.convosim_workspace_name}/api/v2/texter_simulator/endpoint_bearer_token_link"
}

data "aws_ssm_parameter" "summary_bearer_token_link" {
  name = "/${local.convosim_workspace_name}/api/v1/summary/endpoint_bearer_token_link"
}

data "aws_ssm_parameter" "router_api_key_arn" {
  name = "/${local.convosim_workspace_name}/api/v1/router/router_api_key_arn"
}

# ==============================================================================
# DATA SOURCES - WAKANDA-MANAGED SECRETS (READ-ONLY)
# ==============================================================================
# The OBO token and router API key secrets are managed by Wakanda.
# The SSM bearer_token_link param points to this secret ARN at runtime.
#
# Wakanda source: provisioning/workspaces/ctl-prod/serving-endpoint/endpoint-api/secrets/

data "aws_secretsmanager_secret" "wakanda_obo_token" {
  name = "${local.convosim_workspace_name}/api/v2/texter_simulator/service-principal-token"
}

data "aws_secretsmanager_secret" "router_api_key" {
  name = "${local.convosim_workspace_name}/api/v1/router/router_api_key"
}

# ==============================================================================
# SSM PARAMETERS - MESSAGE MONITORING ENDPOINT (HERMES-MANAGED)
# ==============================================================================
# These are new parameters created by hermes for the message_monitoring endpoint.
# No overlap with Wakanda (message_monitoring is hermes-only).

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
# LAMBDA FUNCTION - ENDPOINT API ROUTER
# ==============================================================================
# IMPORTANT: If you change 'environment' or 'function_name' values below,
# you must also update the corresponding default in the GitHub Actions workflow:
# .github/workflows/convosim-lambda-deploy.yml (lambda_name input)
# Format: {workspace_name}-{region}-{environment}-{function_name}
# ==============================================================================

# module "convosim_lambda" and outputs removed in DATA-2094 part 1 (split of
# DATA-2094 destroy for blast-radius policy). SSM params, SP, and OBO secret
# above are removed in follow-up PRs once this apply completes.

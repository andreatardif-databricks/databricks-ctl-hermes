# ==============================================================================
# CTL-PROD SERVICE PRINCIPAL FOR MESSAGE MONITORING ENDPOINT
# ==============================================================================
# Creates a Databricks Service Principal with OBO token for the
# message_monitoring_llm serving endpoint in ctl-prod workspace

module "message_monitoring_service_principal" {
  source = "../../../modules/databricks/service-principal"

  service_display_name  = "${local.workspace_vars.region}-message-monitoring-endpoint"
  workspace_name        = local.workspace_vars.workspace
  region                = local.workspace_vars.region
  databricks_account_id = local.workspace_vars.databricks_account_id

  add_to_pat_group           = true
  create_obo_token           = true
  obo_token_comment          = "OBO token for message_monitoring_llm serving endpoint in ctl-prod"
  obo_token_lifetime_seconds = 31536000 # 365 days

  # Store token in Secrets Manager for Lambda access
  store_token_in_secrets_manager  = true
  secret_manager_arn_for_sp_token = aws_secretsmanager_secret.message_monitoring_obo_token.arn

  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [
        data.databricks_group.data_eng.acl_principal_id
      ]
    }
  ]
}

# Create Secrets Manager secret for the OBO token
resource "aws_secretsmanager_secret" "message_monitoring_obo_token" {
  name        = "${local.workspace_vars.workspace}/api/v1/message_monitoring/service-principal-token"
  description = "OBO token for message_monitoring_llm serving endpoint in ${local.workspace_vars.workspace}"

  tags = merge(
    var.common_tags,
    {
      Name      = "message-monitoring-obo-token"
      Workspace = local.workspace_vars.workspace
      Purpose   = "serving-endpoint-auth"
    }
  )
}

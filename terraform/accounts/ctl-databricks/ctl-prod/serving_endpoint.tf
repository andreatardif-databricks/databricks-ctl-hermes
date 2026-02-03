# ==============================================================================
# MESSAGE MONITORING LLM SERVING ENDPOINT
# ==============================================================================
# Creates the message_monitoring_llm serving endpoint in ctl-prod workspace
# Data Science can update model versions via Databricks UI (lifecycle ignore_changes)

module "message_monitoring_endpoint" {
  source = "../../../modules/databricks/serving-endpoint"

  # Enable endpoint creation mode
  create_endpoint = true
  endpoint_name   = "message_monitoring_llm"
  environment     = local.workspace_vars.environment
  workspace       = local.workspace_vars.workspace
  customer        = local.workspace_vars.customer

  served_models = [
    {
      name                       = "message_monitoring_llm"
      entity_name                = "ctl_prod_presentation.served_models.message_monitoring_llm"
      entity_version             = "1" # Initial version - DS can update via UI
      min_provisioned_throughput = 0   # Enable scale to zero
      max_provisioned_throughput = 3600
      scale_to_zero_enabled      = true
      traffic_percentage         = 100
    }
  ]

  auto_capture_config = {
    catalog_name      = "ctl_prod_presentation"
    schema_name       = "served_models"
    table_name_prefix = "message_monitoring_llm_buffer"
    enabled           = true
  }

  # Allow Data Science to update model versions without Terraform drift
  ignore_served_models_changes = true

  # Permissions
  service_principal_id = module.message_monitoring_service_principal.service_principal_application_id
  permission_level     = "CAN_MANAGE"

  additional_access_controls = [
    {
      group_name       = "databricks-ctl-prod-us-east-1-data-science"
      permission_level = "CAN_QUERY"
    },
    {
      group_name       = "databricks-ctl-prod-us-east-1-data-eng"
      permission_level = "CAN_VIEW"
    }
  ]

  custom_tags = {
    service = "message-monitoring"
    model   = "message_monitoring_llm"
  }
}

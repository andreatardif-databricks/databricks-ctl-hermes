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
      workload_size              = "Small"
      workload_type              = "GPU_XLARGE_8"
      min_provisioned_throughput = 0
      max_provisioned_throughput = 19000
      scale_to_zero_enabled      = false # Keep endpoint running 24/7 to avoid first-request timeouts
      traffic_percentage         = 100
    }
  ]

  # No auto_capture_config - matching existing endpoint in ctl-datascience
  auto_capture_config = null

  # Allow Data Science to update model versions without Terraform drift
  ignore_served_models_changes = true

  # Permissions
  service_principal_id = module.message_monitoring_service_principal.application_id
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

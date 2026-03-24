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
  environment     = var.environment
  workspace       = var.workspace
  customer        = var.customer

  served_models = [
    {
      name                       = "message_monitoring_llm"
      entity_name                = "ctl_prod_presentation.served_models.message_monitoring_llm"
      entity_version             = "1" # Initial version - DS can update via UI
      workload_size              = "Small"
      workload_type              = "GPU_XLARGE_8"
      min_provisioned_throughput = 19000 # Match max to keep endpoint running 24/7
      max_provisioned_throughput = 19000
      scale_to_zero_enabled      = false # Disable scale-to-zero to avoid first-request timeouts
      traffic_percentage         = 100
    }
  ]

  # No auto_capture_config - matching existing endpoint in ctl-datascience
  auto_capture_config = null

  # Allow Data Science to update model versions without Terraform drift
  # NOTE: Configuration changes (scale_to_zero, throughput) must be applied via Databricks UI
  # to avoid endpoint recreation. This lifecycle rule prevents Terraform drift detection.
  # 
  # ⚠️ WARNING: Do NOT change this to false - it will cause Terraform to destroy and recreate
  # the endpoint, resulting in production downtime and loss of endpoint history/metrics.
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
    },
    {
      # Prod account's service principal (us-east-1-prod-api-router)
      # Both Terraform states manage permissions on the same endpoint authoritatively,
      # so each must include the other's SP to avoid revoking access on apply.
      service_principal_id = "675394bf-a328-4314-a1df-3f249e9a69c5" # us-east-1-prod-api-router
      permission_level     = "CAN_QUERY"
    }
  ]

  custom_tags = {
    service = "message-monitoring"
    model   = "message_monitoring_llm"
  }
}

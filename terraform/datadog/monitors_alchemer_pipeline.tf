# terraform/datadog/monitors_alchemer_pipeline.tf
#
# Alchemer survey ingestion pipeline monitors.
# Metrics emitted via HTTP processor branches in the pipeline YAML.
# Reference: DATA-1909

module "alchemer_pipeline_preprod" {
  source = "../modules/datadog/monitors/alchemer-pipeline"

  display_name  = "Preprod"
  env           = "preprod"
  priority      = 3
  slack_channel = "@slack-build-data-eng-internal"
  admin_role_id = data.datadog_role.admin.id
}

output "alchemer_pipeline_preprod_monitor_ids" {
  description = "Alchemer pipeline preprod monitor IDs"
  value       = module.alchemer_pipeline_preprod.monitor_ids
}

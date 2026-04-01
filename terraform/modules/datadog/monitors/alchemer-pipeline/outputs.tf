# terraform/modules/datadog/monitors/alchemer-pipeline/outputs.tf

output "monitor_ids" {
  description = "Map of monitor type to Datadog monitor ID"
  value = {
    survey_errors    = datadog_monitor.survey_errors.id
    no_completion    = datadog_monitor.no_completion.id
    no_files_written = datadog_monitor.no_files_written.id
  }
}

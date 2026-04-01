# terraform/modules/datadog/monitors/redpanda-connect/outputs.tf

output "monitor_ids" {
  description = "Map of monitor type to Datadog monitor ID"
  value = {
    pipeline_stopped       = datadog_monitor.pipeline_stopped.id
    output_errors          = datadog_monitor.output_errors.id
    processor_errors       = datadog_monitor.processor_errors.id
    input_connection_lost  = datadog_monitor.input_connection_lost.id
    output_connection_lost = datadog_monitor.output_connection_lost.id
    output_latency         = datadog_monitor.output_latency.id
    http_5xx_errors        = datadog_monitor.http_5xx_errors.id
    input_output_imbalance = datadog_monitor.input_output_imbalance.id
  }
}

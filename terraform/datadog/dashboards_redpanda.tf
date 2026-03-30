# terraform/datadog/dashboards_redpanda.tf
#
# Data pipeline health dashboard: Redpanda + Chimera Aurora.
# Created via DD API, imported to Terraform for lifecycle management.
# Reference: DATA-1959, DATA-1862

import {
  to = datadog_dashboard_json.data_pipeline_preprod
  id = "prx-tvb-tqp"
}

resource "datadog_dashboard_json" "data_pipeline_preprod" {
  dashboard = file("${path.module}/dashboards_redpanda.json")
}

output "data_pipeline_preprod_dashboard_url" {
  description = "URL for the data pipeline preprod health dashboard (Redpanda + Chimera Aurora)"
  value       = datadog_dashboard_json.data_pipeline_preprod.url
}

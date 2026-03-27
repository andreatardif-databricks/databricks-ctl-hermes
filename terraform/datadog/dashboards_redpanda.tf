# terraform/datadog/dashboards_redpanda.tf
#
# Redpanda preprod cluster health dashboard.
# Created via DD API, imported to Terraform for lifecycle management.
# Reference: DATA-1959

import {
  to = datadog_dashboard_json.redpanda_preprod
  id = "prx-tvb-tqp"
}

resource "datadog_dashboard_json" "redpanda_preprod" {
  dashboard = file("${path.module}/dashboards_redpanda.json")
}

output "redpanda_preprod_dashboard_url" {
  description = "URL for the Redpanda preprod cluster health dashboard"
  value       = datadog_dashboard_json.redpanda_preprod.url
}

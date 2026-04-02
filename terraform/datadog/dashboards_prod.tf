# terraform/datadog/dashboards_prod.tf
#
# Prod data pipeline health dashboard: Redpanda + Chimera Aurora.
# Reference: DATA-1959, DATA-1862

resource "datadog_dashboard_json" "data_pipeline_prod" {
  dashboard = file("${path.module}/dashboards_prod.json")
}

output "data_pipeline_prod_dashboard_url" {
  description = "URL for the prod data pipeline health dashboard"
  value       = datadog_dashboard_json.data_pipeline_prod.url
}

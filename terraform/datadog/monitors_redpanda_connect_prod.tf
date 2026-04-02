# terraform/datadog/monitors_redpanda_connect_prod.tf
#
# Redpanda Connect pipeline monitors for prod.
# Reference: DATA-1959

module "redpanda_connect_prod" {
  source = "../modules/datadog/monitors/redpanda-connect"

  cluster_name  = "Prod"
  env           = "prod"
  priority      = 1
  slack_channel = "@slack-build-data-eng-internal"
  pagerduty     = ""
  admin_role_id = data.datadog_role.admin.id
  extra_tags    = ["cluster:ctl-chimera-prod-cluster"]
}

output "redpanda_connect_prod_monitor_ids" {
  description = "Redpanda Connect prod monitor IDs"
  value       = module.redpanda_connect_prod.monitor_ids
}

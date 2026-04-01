# terraform/datadog/monitors_redpanda_connect.tf
#
# Redpanda Connect pipeline monitors for preprod.
# Reference: DATA-1959

module "redpanda_connect_preprod" {
  source = "../modules/datadog/monitors/redpanda-connect"

  cluster_name  = "Preprod"
  env           = "preprod"
  priority      = 3
  slack_channel = "@slack-build-data-eng-internal"
  admin_role_id = data.datadog_role.admin.id
  extra_tags    = ["cluster:ctl-chimera-preprod-cluster"]
}

# Monitors
output "redpanda_connect_preprod_monitor_ids" {
  description = "Redpanda Connect preprod monitor IDs"
  value       = module.redpanda_connect_preprod.monitor_ids
}

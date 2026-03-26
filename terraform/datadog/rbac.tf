# terraform/datadog/rbac.tf
#
# Custom RBAC roles and permissions.
#
# IMPORTANT: After applying new roles with log index restrictions, you must
# manually configure the restriction query in Datadog UI:
#   Organization Settings -> Data Access -> Restriction Queries
# Terraform does not support managing Logs Restriction Queries yet.
# (see: github.com/DataDog/terraform-provider-datadog/issues/1680)

data "datadog_permissions" "all" {}

resource "datadog_role" "databricks_logs_reader" {
  name = "Databricks Logs Reader"

  # logs_read_data - allows reading log data (scoped by restriction query)
  permission {
    id = data.datadog_permissions.all.permissions.logs_read_data
  }

  # logs_read_index_data - allows reading indexed log data
  permission {
    id = data.datadog_permissions.all.permissions.logs_read_index_data
  }
}

# terraform/datadog/outputs.tf

# Log indexes
output "databricks_logs_index_id" {
  description = "ID of the Databricks logs index"
  value       = datadog_logs_index.databricks.id
}

output "databricks_logs_index_name" {
  description = "Name of the Databricks logs index"
  value       = datadog_logs_index.databricks.name
}

# RBAC
output "databricks_logs_reader_role_id" {
  description = "ID of the Databricks Logs Reader role"
  value       = datadog_role.databricks_logs_reader.id
}

output "databricks_logs_reader_role_name" {
  description = "Name of the Databricks Logs Reader role"
  value       = datadog_role.databricks_logs_reader.name
}

# Monitors
output "chimera_aurora_monitor_ids" {
  description = "Chimera Aurora monitor IDs by environment"
  value       = { for k, v in module.chimera_aurora : k => v.monitor_ids }
}

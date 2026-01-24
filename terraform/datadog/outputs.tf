output "databricks_logs_index_id" {
  description = "ID of the Databricks logs index"
  value       = datadog_logs_index.databricks.id
}

output "databricks_logs_index_name" {
  description = "Name of the Databricks logs index"
  value       = datadog_logs_index.databricks.name
}

output "databricks_logs_reader_role_id" {
  description = "ID of the Databricks Logs Reader role"
  value       = datadog_role.databricks_logs_reader.id
}

output "databricks_logs_reader_role_name" {
  description = "Name of the Databricks Logs Reader role"
  value       = datadog_role.databricks_logs_reader.name
}

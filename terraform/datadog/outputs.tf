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

# Chimera Aurora monitors
output "chimera_rds_monitor_ids" {
  description = "Chimera Aurora monitor IDs by type and environment"
  value = {
    replication_slot_lag = { for k, v in module.chimera_rds_replication_slot_lag : k => v.id }
    wal_disk_usage       = { for k, v in module.chimera_rds_wal_disk_usage : k => v.id }
    acu_utilization      = { for k, v in module.chimera_rds_acu_utilization : k => v.id }
    cpu_utilization      = { for k, v in module.chimera_rds_cpu_utilization : k => v.id }
    deadlocks            = { for k, v in module.chimera_rds_deadlocks : k => v.id }
  }
}

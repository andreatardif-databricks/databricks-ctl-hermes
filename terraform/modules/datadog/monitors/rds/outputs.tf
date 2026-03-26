# terraform/modules/datadog/monitors/rds/outputs.tf

output "monitor_ids" {
  description = "Map of monitor type to Datadog monitor ID"
  value = {
    replication_slot_lag = datadog_monitor.replication_slot_lag.id
    wal_disk_usage       = datadog_monitor.wal_disk_usage.id
    acu_utilization      = datadog_monitor.acu_utilization.id
    cpu_utilization      = datadog_monitor.cpu_utilization.id
    deadlocks            = datadog_monitor.deadlocks.id
  }
}

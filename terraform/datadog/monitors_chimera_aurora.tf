# ==============================================================================
# CHIMERA AURORA DATABASE HEALTH MONITORS
# ==============================================================================
# Monitors for Chimera Aurora Serverless v2 clusters across all environments.
# Covers replication slot lag, WAL disk usage, ACU capacity, CPU, and deadlocks.
#
# Reference: DATA-1862

data "datadog_role" "admin" {
  filter = "Datadog Admin Role"
}

locals {
  chimera_clusters = {
    dev = {
      cluster_id    = "shared-chimera-dev-backend"
      env           = "chimera-dev"
      slack_channel = "@slack-chimera-us-dev-alerts"
      priority      = 3
      pagerduty     = ""
    }
    stg = {
      cluster_id    = "shared-chimera-stg-backend"
      env           = "chimera-stg"
      slack_channel = "@slack-chimera-us-dev-alerts"
      priority      = 3
      pagerduty     = ""
    }
    prod = {
      cluster_id    = "shared-chimera-prod-backend"
      env           = "chimera-prod"
      slack_channel = "@slack-chimera-us-prod-alerts"
      priority      = 1
      pagerduty     = "@pagerduty-USChimera"
    }
  }
}

# ------------------------------------------------------------------------------
# 1. Replication Slot Lag
# ------------------------------------------------------------------------------

module "chimera_rds_replication_slot_lag" {
  for_each = local.chimera_clusters
  source   = "../modules/datadog/rds-monitor"

  name  = "Chimera RDS ${title(each.key)} - Replication Slot Lag"
  query = "avg(last_15m):avg:aws.rds.oldest_replication_slot_lag{dbclusteridentifier:${each.value.cluster_id}} > 5368709120"

  message = <<-EOT
    **Replication slot lag is growing on ${each.value.cluster_id}.**

    **Current Lag:** {{value}} bytes
    **Cluster:** ${each.value.cluster_id}
    **Environment:** ${each.value.env}

    High replication slot lag means WAL segments are accumulating because a consumer
    (likely Redpanda Connect CDC) is not keeping up or has disconnected. If left
    unchecked, this will fill the disk.

    **Investigation:**
    1. Check if the Redpanda Connect pipeline is running and healthy
    2. Query active replication slots: `SELECT slot_name, active, pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn) AS lag_bytes FROM pg_replication_slots;`
    3. If a slot is inactive and orphaned, consider dropping it: `SELECT pg_drop_replication_slot('slot_name');`
    4. Check transaction_logs_disk_usage in CloudWatch for disk pressure

    ${each.value.pagerduty != "" ? "${each.value.slack_channel} ${each.value.pagerduty}" : each.value.slack_channel}
    EOT

  tags = [
    "customer:shared",
    "managed-by:terraform",
    "project:chimera",
    "service:rds",
    "monitor-type:replication-slot-lag",
    "env:${each.value.env}",
  ]

  priority           = each.value.priority
  admin_role_id      = data.datadog_role.admin.id
  critical_threshold = 5368709120
  warning_threshold  = 1073741824
  renotify_statuses  = ["alert", "no data"]
}

# ------------------------------------------------------------------------------
# 2. Transaction Logs Disk Usage
# ------------------------------------------------------------------------------

module "chimera_rds_wal_disk_usage" {
  for_each = local.chimera_clusters
  source   = "../modules/datadog/rds-monitor"

  name  = "Chimera RDS ${title(each.key)} - Transaction Logs Disk Usage"
  query = "avg(last_15m):avg:aws.rds.transaction_logs_disk_usage{dbclusteridentifier:${each.value.cluster_id}} > 10737418240"

  message = <<-EOT
    **WAL disk usage is high on ${each.value.cluster_id}.**

    **Current Usage:** {{value}} bytes
    **Cluster:** ${each.value.cluster_id}
    **Environment:** ${each.value.env}

    High transaction log disk usage means WAL segments are not being cleaned up.
    Common causes: orphaned replication slots, long-running transactions, or
    replication consumers falling behind.

    **Investigation:**
    1. Check replication slot lag (companion monitor)
    2. Look for long-running transactions: `SELECT pid, age(clock_timestamp(), xact_start), query FROM pg_stat_activity WHERE state != 'idle' ORDER BY xact_start;`
    3. Check if any replication slots are inactive: `SELECT slot_name, active FROM pg_replication_slots;`
    4. Monitor Aurora storage in CloudWatch

    ${each.value.pagerduty != "" ? "${each.value.slack_channel} ${each.value.pagerduty}" : each.value.slack_channel}
    EOT

  tags = [
    "customer:shared",
    "managed-by:terraform",
    "project:chimera",
    "service:rds",
    "monitor-type:wal-disk-usage",
    "env:${each.value.env}",
  ]

  priority           = each.value.priority
  admin_role_id      = data.datadog_role.admin.id
  critical_threshold = 10737418240
  warning_threshold  = 2147483648
  renotify_statuses  = ["alert", "no data"]
}

# ------------------------------------------------------------------------------
# 3. Serverless Database Capacity (ACU Utilization)
# ------------------------------------------------------------------------------

module "chimera_rds_acu_utilization" {
  for_each = local.chimera_clusters
  source   = "../modules/datadog/rds-monitor"

  name  = "Chimera RDS ${title(each.key)} - ACU Capacity Near Maximum"
  query = "avg(last_15m):avg:aws.rds.serverless_database_capacity{dbclusteridentifier:${each.value.cluster_id}} > 1.9"

  message = <<-EOT
    **Aurora Serverless v2 capacity is near maximum on ${each.value.cluster_id}.**

    **Current ACU:** {{value}}
    **Max ACU:** 2.0
    **Cluster:** ${each.value.cluster_id}
    **Environment:** ${each.value.env}

    The cluster is running near its ACU ceiling. Performance will degrade if demand
    exceeds available capacity. Consider increasing the max ACU setting or
    investigating what's driving the load.

    **Investigation:**
    1. Check for slow/heavy queries: `SELECT pid, query, state, wait_event FROM pg_stat_activity WHERE state = 'active';`
    2. Review CPU utilization (companion monitor)
    3. Check if CDC replication is causing additional load
    4. Consider bumping max ACU if this is sustained

    ${each.value.pagerduty != "" ? "${each.value.slack_channel} ${each.value.pagerduty}" : each.value.slack_channel}
    EOT

  tags = [
    "customer:shared",
    "managed-by:terraform",
    "project:chimera",
    "service:rds",
    "monitor-type:acu-capacity",
    "env:${each.value.env}",
  ]

  priority           = each.value.priority
  admin_role_id      = data.datadog_role.admin.id
  critical_threshold = 1.9
  warning_threshold  = 1.6
}

# ------------------------------------------------------------------------------
# 4. CPU Utilization
# ------------------------------------------------------------------------------

module "chimera_rds_cpu_utilization" {
  for_each = local.chimera_clusters
  source   = "../modules/datadog/rds-monitor"

  name  = "Chimera RDS ${title(each.key)} - High CPU Utilization"
  query = "avg(last_15m):avg:aws.rds.cpuutilization{dbclusteridentifier:${each.value.cluster_id}} > 90"

  message = <<-EOT
    **CPU utilization is high on ${each.value.cluster_id}.**

    **Current CPU:** {{value}}%
    **Cluster:** ${each.value.cluster_id}
    **Environment:** ${each.value.env}

    Sustained high CPU on Aurora Serverless v2 means the cluster is at or near its
    ACU limit. Check the ACU capacity monitor as well.

    **Investigation:**
    1. Check active queries: `SELECT pid, query, state, wait_event FROM pg_stat_activity WHERE state = 'active';`
    2. Look for missing indexes or sequential scans: `SELECT relname, seq_scan, idx_scan FROM pg_stat_user_tables WHERE seq_scan > 1000 ORDER BY seq_scan DESC;`
    3. Check if CDC replication is adding significant read load
    4. Review recent application changes that may have introduced expensive queries

    ${each.value.pagerduty != "" ? "${each.value.slack_channel} ${each.value.pagerduty}" : each.value.slack_channel}
    EOT

  tags = [
    "customer:shared",
    "managed-by:terraform",
    "project:chimera",
    "service:rds",
    "monitor-type:cpu-utilization",
    "env:${each.value.env}",
  ]

  priority           = each.value.priority
  admin_role_id      = data.datadog_role.admin.id
  critical_threshold = 90
  warning_threshold  = 70
}

# ------------------------------------------------------------------------------
# 5. Deadlocks
# ------------------------------------------------------------------------------

module "chimera_rds_deadlocks" {
  for_each = local.chimera_clusters
  source   = "../modules/datadog/rds-monitor"

  name  = "Chimera RDS ${title(each.key)} - Deadlocks Detected"
  query = "sum(last_15m):sum:aws.rds.deadlocks{dbclusteridentifier:${each.value.cluster_id}} > 0"

  message = <<-EOT
    **Deadlocks detected on ${each.value.cluster_id}.**

    **Deadlock Count:** {{value}}
    **Cluster:** ${each.value.cluster_id}
    **Environment:** ${each.value.env}

    Deadlocks indicate concurrent transactions are competing for the same resources
    in incompatible ways. Occasional deadlocks can be normal, but persistent ones
    point to an application or schema issue.

    **Investigation:**
    1. Check PostgreSQL logs for deadlock details (log_lock_waits should be enabled)
    2. Look at pg_stat_activity for blocking queries: `SELECT * FROM pg_stat_activity WHERE wait_event_type = 'Lock';`
    3. Review recent application changes for new transaction patterns
    4. Check if CDC-related queries are involved

    ${each.value.pagerduty != "" ? "${each.value.slack_channel} ${each.value.pagerduty}" : each.value.slack_channel}
    EOT

  tags = [
    "customer:shared",
    "managed-by:terraform",
    "project:chimera",
    "service:rds",
    "monitor-type:deadlocks",
    "env:${each.value.env}",
  ]

  priority             = each.value.priority
  admin_role_id        = data.datadog_role.admin.id
  critical_threshold   = 0
  on_missing_data      = "default"
  renotify_interval    = 30
  renotify_occurrences = 5
}

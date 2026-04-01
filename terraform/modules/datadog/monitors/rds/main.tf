# terraform/modules/datadog/monitors/rds/main.tf
#
# All standard monitors for an Aurora/RDS cluster.
# Pass a cluster identity + notification config, get a full monitor pack.

terraform {
  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = ">= 3.0"
    }
  }
}

locals {
  notify = var.pagerduty != "" ? "${var.slack_channel} ${var.pagerduty} @dataeng" : "${var.slack_channel} @dataeng"

  common_tags = concat([
    "managed-by:terraform",
    "project:${var.project}",
    "service:rds",
    "env:${var.env}",
  ], var.extra_tags)
}

# ------------------------------------------------------------------------------
# 1. Replication Slot Lag
# ------------------------------------------------------------------------------

resource "datadog_monitor" "replication_slot_lag" {
  name  = "${var.display_name} - Replication Slot Lag"
  type  = "query alert"
  query = "avg(last_15m):avg:aws.rds.oldest_replication_slot_lag{dbclusteridentifier:${var.cluster_id}} > ${var.replication_lag_critical}"

  message = <<-EOT
    **Replication slot lag is growing on ${var.cluster_id}.**

    **Current Lag:** {{value}} bytes
    **Cluster:** ${var.cluster_id}
    **Environment:** ${var.env}

    High replication slot lag means WAL segments are accumulating because a consumer
    (likely Redpanda Connect CDC) is not keeping up or has disconnected. If left
    unchecked, this will fill the disk.

    **Investigation:**
    1. Check if the Redpanda Connect pipeline is running and healthy
    2. Query active replication slots: `SELECT slot_name, active, pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn) AS lag_bytes FROM pg_replication_slots;`
    3. If a slot is inactive and orphaned, consider dropping it: `SELECT pg_drop_replication_slot('slot_name');`
    4. Check transaction_logs_disk_usage in CloudWatch for disk pressure

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:replication-slot-lag"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  evaluation_delay     = 60
  on_missing_data      = "show_and_notify_no_data"
  renotify_interval    = 15
  renotify_occurrences = 10
  renotify_statuses    = ["alert", "no data"]
  require_full_window  = false

  monitor_thresholds {
    critical = var.replication_lag_critical
    warning  = var.replication_lag_warning
  }
}

# ------------------------------------------------------------------------------
# 2. Transaction Logs Disk Usage
# ------------------------------------------------------------------------------

resource "datadog_monitor" "wal_disk_usage" {
  name  = "${var.display_name} - Transaction Logs Disk Usage"
  type  = "query alert"
  query = "avg(last_15m):avg:aws.rds.transaction_logs_disk_usage{dbclusteridentifier:${var.cluster_id}} > ${var.wal_disk_critical}"

  message = <<-EOT
    **WAL disk usage is high on ${var.cluster_id}.**

    **Current Usage:** {{value}} bytes
    **Cluster:** ${var.cluster_id}
    **Environment:** ${var.env}

    High transaction log disk usage means WAL segments are not being cleaned up.
    Common causes: orphaned replication slots, long-running transactions, or
    replication consumers falling behind.

    **Investigation:**
    1. Check replication slot lag (companion monitor)
    2. Look for long-running transactions: `SELECT pid, age(clock_timestamp(), xact_start), query FROM pg_stat_activity WHERE state != 'idle' ORDER BY xact_start;`
    3. Check if any replication slots are inactive: `SELECT slot_name, active FROM pg_replication_slots;`
    4. Monitor Aurora storage in CloudWatch

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:wal-disk-usage"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  evaluation_delay     = 60
  on_missing_data      = "show_and_notify_no_data"
  renotify_interval    = 15
  renotify_occurrences = 10
  renotify_statuses    = ["alert", "no data"]
  require_full_window  = false

  monitor_thresholds {
    critical = var.wal_disk_critical
    warning  = var.wal_disk_warning
  }
}

# ------------------------------------------------------------------------------
# 3. Serverless Database Capacity (ACU Utilization)
# ------------------------------------------------------------------------------

resource "datadog_monitor" "acu_utilization" {
  name  = "${var.display_name} - ACU Capacity Near Maximum"
  type  = "query alert"
  query = "avg(last_15m):avg:aws.rds.serverless_database_capacity{dbclusteridentifier:${var.cluster_id}} > ${var.acu_critical}"

  message = <<-EOT
    **Aurora Serverless v2 capacity is near maximum on ${var.cluster_id}.**

    **Current ACU:** {{value}}
    **Max ACU:** 2.0
    **Cluster:** ${var.cluster_id}
    **Environment:** ${var.env}

    The cluster is running near its ACU ceiling. Performance will degrade if demand
    exceeds available capacity. Consider increasing the max ACU setting or
    investigating what's driving the load.

    **Investigation:**
    1. Check for slow/heavy queries: `SELECT pid, query, state, wait_event FROM pg_stat_activity WHERE state = 'active';`
    2. Review CPU utilization (companion monitor)
    3. Check if CDC replication is causing additional load
    4. Consider bumping max ACU if this is sustained

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:acu-capacity"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  evaluation_delay     = 60
  on_missing_data      = "show_and_notify_no_data"
  renotify_interval    = 15
  renotify_occurrences = 10
  renotify_statuses    = ["alert"]
  require_full_window  = false

  monitor_thresholds {
    critical = var.acu_critical
    warning  = var.acu_warning
  }
}

# ------------------------------------------------------------------------------
# 4. CPU Utilization
# ------------------------------------------------------------------------------

resource "datadog_monitor" "cpu_utilization" {
  name  = "${var.display_name} - High CPU Utilization"
  type  = "query alert"
  query = "avg(last_15m):avg:aws.rds.cpuutilization{dbclusteridentifier:${var.cluster_id}} > ${var.cpu_critical}"

  message = <<-EOT
    **CPU utilization is high on ${var.cluster_id}.**

    **Current CPU:** {{value}}%
    **Cluster:** ${var.cluster_id}
    **Environment:** ${var.env}

    Sustained high CPU on Aurora Serverless v2 means the cluster is at or near its
    ACU limit. Check the ACU capacity monitor as well.

    **Investigation:**
    1. Check active queries: `SELECT pid, query, state, wait_event FROM pg_stat_activity WHERE state = 'active';`
    2. Look for missing indexes or sequential scans: `SELECT relname, seq_scan, idx_scan FROM pg_stat_user_tables WHERE seq_scan > 1000 ORDER BY seq_scan DESC;`
    3. Check if CDC replication is adding significant read load
    4. Review recent application changes that may have introduced expensive queries

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:cpu-utilization"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  evaluation_delay     = 60
  on_missing_data      = "show_and_notify_no_data"
  renotify_interval    = 15
  renotify_occurrences = 10
  renotify_statuses    = ["alert"]
  require_full_window  = false

  monitor_thresholds {
    critical = var.cpu_critical
    warning  = var.cpu_warning
  }
}

# ------------------------------------------------------------------------------
# 5. Deadlocks
# ------------------------------------------------------------------------------

resource "datadog_monitor" "deadlocks" {
  name  = "${var.display_name} - Deadlocks Detected"
  type  = "query alert"
  query = "sum(last_15m):sum:aws.rds.deadlocks{dbclusteridentifier:${var.cluster_id}} > 0"

  message = <<-EOT
    **Deadlocks detected on ${var.cluster_id}.**

    **Deadlock Count:** {{value}}
    **Cluster:** ${var.cluster_id}
    **Environment:** ${var.env}

    Deadlocks indicate concurrent transactions are competing for the same resources
    in incompatible ways. Occasional deadlocks can be normal, but persistent ones
    point to an application or schema issue.

    **Investigation:**
    1. Check PostgreSQL logs for deadlock details (log_lock_waits should be enabled)
    2. Look at pg_stat_activity for blocking queries: `SELECT * FROM pg_stat_activity WHERE wait_event_type = 'Lock';`
    3. Review recent application changes for new transaction patterns
    4. Check if CDC-related queries are involved

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:deadlocks"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  evaluation_delay     = 60
  on_missing_data      = "default"
  renotify_interval    = 30
  renotify_occurrences = 5
  renotify_statuses    = ["alert"]
  require_full_window  = false

  monitor_thresholds {
    critical = 0
  }
}

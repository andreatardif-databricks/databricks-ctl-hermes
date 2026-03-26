# terraform/datadog/monitors_chimera_aurora.tf
#
# Chimera Aurora Serverless v2 monitors across all environments.
# Reference: DATA-1862

data "datadog_role" "admin" {
  filter = "Datadog Admin Role"
}

locals {
  chimera_clusters = {
    dev = {
      cluster_id    = "shared-chimera-dev-backend"
      display_name  = "Chimera RDS Dev"
      env           = "chimera-dev"
      slack_channel = "@slack-chimera-us-dev-alerts"
      priority      = 3
      pagerduty     = ""
    }
    stg = {
      cluster_id    = "shared-chimera-stg-backend"
      display_name  = "Chimera RDS Stg"
      env           = "chimera-stg"
      slack_channel = "@slack-chimera-us-dev-alerts"
      priority      = 3
      pagerduty     = ""
    }
    prod = {
      cluster_id    = "shared-chimera-prod-backend"
      display_name  = "Chimera RDS Prod"
      env           = "chimera-prod"
      slack_channel = "@slack-chimera-us-prod-alerts"
      priority      = 1
      pagerduty     = "@pagerduty-USChimera"
    }
  }
}

module "chimera_aurora" {
  for_each = local.chimera_clusters
  source   = "../modules/datadog/monitors/rds"

  cluster_id    = each.value.cluster_id
  display_name  = each.value.display_name
  env           = each.value.env
  project       = "chimera"
  priority      = each.value.priority
  slack_channel = each.value.slack_channel
  pagerduty     = each.value.pagerduty
  admin_role_id = data.datadog_role.admin.id
  extra_tags    = ["customer:shared"]
}

# ==============================================================================
# STATE MOVES
# ==============================================================================
# The 15 existing monitors were previously created via 5 separate module calls
# (one per monitor type) each with for_each over environments. Now they're
# created by a single module call per environment. These moved blocks tell
# Terraform to update the state without destroying/recreating the monitors.

# Replication Slot Lag
moved {
  from = module.chimera_rds_replication_slot_lag["dev"].datadog_monitor.this
  to   = module.chimera_aurora["dev"].datadog_monitor.replication_slot_lag
}
moved {
  from = module.chimera_rds_replication_slot_lag["stg"].datadog_monitor.this
  to   = module.chimera_aurora["stg"].datadog_monitor.replication_slot_lag
}
moved {
  from = module.chimera_rds_replication_slot_lag["prod"].datadog_monitor.this
  to   = module.chimera_aurora["prod"].datadog_monitor.replication_slot_lag
}

# WAL Disk Usage
moved {
  from = module.chimera_rds_wal_disk_usage["dev"].datadog_monitor.this
  to   = module.chimera_aurora["dev"].datadog_monitor.wal_disk_usage
}
moved {
  from = module.chimera_rds_wal_disk_usage["stg"].datadog_monitor.this
  to   = module.chimera_aurora["stg"].datadog_monitor.wal_disk_usage
}
moved {
  from = module.chimera_rds_wal_disk_usage["prod"].datadog_monitor.this
  to   = module.chimera_aurora["prod"].datadog_monitor.wal_disk_usage
}

# ACU Utilization
moved {
  from = module.chimera_rds_acu_utilization["dev"].datadog_monitor.this
  to   = module.chimera_aurora["dev"].datadog_monitor.acu_utilization
}
moved {
  from = module.chimera_rds_acu_utilization["stg"].datadog_monitor.this
  to   = module.chimera_aurora["stg"].datadog_monitor.acu_utilization
}
moved {
  from = module.chimera_rds_acu_utilization["prod"].datadog_monitor.this
  to   = module.chimera_aurora["prod"].datadog_monitor.acu_utilization
}

# CPU Utilization
moved {
  from = module.chimera_rds_cpu_utilization["dev"].datadog_monitor.this
  to   = module.chimera_aurora["dev"].datadog_monitor.cpu_utilization
}
moved {
  from = module.chimera_rds_cpu_utilization["stg"].datadog_monitor.this
  to   = module.chimera_aurora["stg"].datadog_monitor.cpu_utilization
}
moved {
  from = module.chimera_rds_cpu_utilization["prod"].datadog_monitor.this
  to   = module.chimera_aurora["prod"].datadog_monitor.cpu_utilization
}

# Deadlocks
moved {
  from = module.chimera_rds_deadlocks["dev"].datadog_monitor.this
  to   = module.chimera_aurora["dev"].datadog_monitor.deadlocks
}
moved {
  from = module.chimera_rds_deadlocks["stg"].datadog_monitor.this
  to   = module.chimera_aurora["stg"].datadog_monitor.deadlocks
}
moved {
  from = module.chimera_rds_deadlocks["prod"].datadog_monitor.this
  to   = module.chimera_aurora["prod"].datadog_monitor.deadlocks
}

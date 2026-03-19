terraform {
  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = ">= 3.0"
    }
  }
}

resource "datadog_monitor" "this" {
  name    = var.name
  type    = "query alert"
  query   = var.query
  message = var.message

  tags = var.tags

  priority         = var.priority
  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  evaluation_delay     = 60
  on_missing_data      = var.on_missing_data
  renotify_interval    = var.renotify_interval
  renotify_occurrences = var.renotify_occurrences
  renotify_statuses    = var.renotify_statuses
  require_full_window  = false

  monitor_thresholds {
    critical = var.critical_threshold
    warning  = var.warning_threshold
  }
}

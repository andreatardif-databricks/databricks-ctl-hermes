# terraform/modules/datadog/monitors/rds/variables.tf
#
# Input: one RDS cluster's identity + notification config.
# Output: all standard monitors for that cluster.

variable "cluster_id" {
  description = "RDS cluster identifier (e.g. shared-chimera-dev-backend)"
  type        = string
}

variable "display_name" {
  description = "Human-readable name prefix (e.g. Chimera Dev)"
  type        = string
}

variable "env" {
  description = "Environment tag value (e.g. chimera-dev)"
  type        = string
}

variable "project" {
  description = "Project tag value (e.g. chimera)"
  type        = string
}

variable "priority" {
  description = "Monitor priority (1 = highest, 5 = lowest)"
  type        = number
}

variable "slack_channel" {
  description = "Slack @mention for notifications"
  type        = string
}

variable "pagerduty" {
  description = "PagerDuty @mention for critical alerts (empty string to skip)"
  type        = string
  default     = ""
}

variable "admin_role_id" {
  description = "Datadog Admin Role ID used to restrict monitor edits"
  type        = string
}

variable "extra_tags" {
  description = "Additional tags to apply to all monitors in this pack"
  type        = list(string)
  default     = []
}

# Threshold overrides -- sensible defaults baked in, override per cluster if needed

variable "replication_lag_critical" {
  description = "Replication slot lag critical threshold (bytes)"
  type        = number
  default     = 5368709120 # 5 GB
}

variable "replication_lag_warning" {
  description = "Replication slot lag warning threshold (bytes)"
  type        = number
  default     = 1073741824 # 1 GB
}

variable "wal_disk_critical" {
  description = "Transaction logs disk usage critical threshold (bytes)"
  type        = number
  default     = 10737418240 # 10 GB
}

variable "wal_disk_warning" {
  description = "Transaction logs disk usage warning threshold (bytes)"
  type        = number
  default     = 2147483648 # 2 GB
}

variable "acu_critical" {
  description = "ACU capacity critical threshold"
  type        = number
  default     = 1.9
}

variable "acu_warning" {
  description = "ACU capacity warning threshold"
  type        = number
  default     = 1.6
}

variable "cpu_critical" {
  description = "CPU utilization critical threshold (%)"
  type        = number
  default     = 90
}

variable "cpu_warning" {
  description = "CPU utilization warning threshold (%)"
  type        = number
  default     = 70
}

variable "name" {
  description = "Monitor display name"
  type        = string
}

variable "query" {
  description = "Datadog monitor query"
  type        = string
}

variable "message" {
  description = "Notification message body (supports @mentions)"
  type        = string
}

variable "tags" {
  description = "List of tags to apply to the monitor"
  type        = list(string)
}

variable "priority" {
  description = "Monitor priority (1 = highest, 5 = lowest)"
  type        = number
}

variable "admin_role_id" {
  description = "Datadog Admin Role ID used to restrict monitor edits"
  type        = string
}

variable "critical_threshold" {
  description = "Critical alert threshold value"
  type        = number
}

variable "warning_threshold" {
  description = "Warning alert threshold value. Set to null to omit."
  type        = number
  default     = null
}

variable "on_missing_data" {
  description = "Behaviour when no data is received (default, show_no_data, show_and_notify_no_data, resolve)"
  type        = string
  default     = "show_and_notify_no_data"
}

variable "renotify_interval" {
  description = "Minutes between re-notifications while the monitor is in an alert state"
  type        = number
  default     = 15
}

variable "renotify_occurrences" {
  description = "Maximum number of re-notifications to send"
  type        = number
  default     = 10
}

variable "renotify_statuses" {
  description = "Monitor statuses that trigger re-notifications"
  type        = list(string)
  default     = ["alert"]
}

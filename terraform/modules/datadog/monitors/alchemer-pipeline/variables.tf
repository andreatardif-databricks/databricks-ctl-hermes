# terraform/modules/datadog/monitors/alchemer-pipeline/variables.tf

variable "env" {
  description = "Environment tag value (e.g. preprod)"
  type        = string
}

variable "display_name" {
  description = "Display name for monitor titles (e.g. Preprod, Prod)"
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
  description = "Additional tags to apply to all monitors"
  type        = list(string)
  default     = []
}

# Threshold overrides

variable "no_completion_window" {
  description = "Hours before alerting on missing pipeline completion event"
  type        = string
  default     = "26h"
}

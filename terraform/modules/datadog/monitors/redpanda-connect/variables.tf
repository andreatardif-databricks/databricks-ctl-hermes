# terraform/modules/datadog/monitors/redpanda-connect/variables.tf
#
# Input: notification config + thresholds.
# Output: all standard monitors for Redpanda Connect pipelines.

variable "env" {
  description = "Environment tag value (e.g. preprod)"
  type        = string
}

variable "cluster_name" {
  description = "Redpanda cluster display name for monitor titles"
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

variable "output_error_critical" {
  description = "Output error count critical threshold"
  type        = number
  default     = 0
}

variable "processor_error_critical" {
  description = "Processor error count critical threshold"
  type        = number
  default     = 0
}

variable "output_latency_ns_critical" {
  description = "Output latency critical threshold (nanoseconds)"
  type        = number
  default     = 5000000000 # 5 seconds
}

variable "output_latency_ns_warning" {
  description = "Output latency warning threshold (nanoseconds)"
  type        = number
  default     = 2000000000 # 2 seconds
}

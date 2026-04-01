# terraform/modules/datadog/monitors/redpanda-connect/main.tf
#
# Monitors for Redpanda Connect (Benthos) pipelines.
# Covers pipeline throughput, errors, connections, and latency.
# Reference: DATA-1959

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
    "project:hermes",
    "service:redpanda-connect",
    "env:${var.env}",
  ], var.extra_tags)
}

# ------------------------------------------------------------------------------
# 1. Pipeline Stopped Producing (MUTED - not enough baseline data yet)
# ------------------------------------------------------------------------------

resource "datadog_monitor" "pipeline_stopped" {
  name  = "[Redpanda Connect] ${var.cluster_name} - Pipeline stopped producing"
  type  = "query alert"
  query = "sum(last_30m):sum:redpanda.output_batch_sent.count{env:${var.env}} by {pipeline_id}.as_count() < 1"

  message = <<-EOT
    **A Redpanda Connect pipeline has stopped producing output.**

    **Pipeline ID:** {{pipeline_id.name}}
    **Environment:** ${var.env}

    No output batches sent in the last 30 minutes. The pipeline may have
    crashed, stalled, or lost its input connection.

    **Investigation:**
    1. Check Redpanda Cloud console for pipeline status
    2. Check pipeline logs for errors
    3. Verify input source is available (DB, API, etc.)

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:pipeline-stopped"])
  priority = var.priority

  # MUTED: not enough baseline data to avoid false positives.
  # Remove draft_status = "draft" when ready to activate.
  draft_status     = "draft"
  restricted_roles = [var.admin_role_id]

  evaluation_delay     = 120
  on_missing_data      = "default"
  renotify_interval    = 30
  renotify_occurrences = 5
  renotify_statuses    = ["alert"]
  require_full_window  = false

  monitor_thresholds {
    critical = 1
  }
}

# ------------------------------------------------------------------------------
# 2. Output Errors
# ------------------------------------------------------------------------------

resource "datadog_monitor" "output_errors" {
  name  = "[Redpanda Connect] ${var.cluster_name} - Output errors detected"
  type  = "query alert"
  query = "sum(last_15m):sum:redpanda.output_error.count{env:${var.env}} by {pipeline_id}.as_count() > ${var.output_error_critical}"

  message = <<-EOT
    **Output errors detected on a Redpanda Connect pipeline.**

    **Pipeline ID:** {{pipeline_id.name}}
    **Error Count:** {{value}}
    **Environment:** ${var.env}

    The pipeline is failing to write to its output (S3, database, etc.).
    Data may be accumulating in the input buffer or being dropped.

    **Investigation:**
    1. Check pipeline logs for specific error messages
    2. Verify output target is reachable (S3 permissions, DB connectivity)
    3. Check if output credentials have expired
    4. Look for throttling or rate limiting on the target

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:output-errors"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  evaluation_delay     = 60
  on_missing_data      = "default"
  renotify_interval    = 15
  renotify_occurrences = 10
  renotify_statuses    = ["alert"]
  require_full_window  = false

  monitor_thresholds {
    critical = var.output_error_critical
  }
}

# ------------------------------------------------------------------------------
# 3. Processor Errors
# ------------------------------------------------------------------------------

resource "datadog_monitor" "processor_errors" {
  name  = "[Redpanda Connect] ${var.cluster_name} - Processor errors detected"
  type  = "query alert"
  query = "sum(last_15m):sum:redpanda.processor_error.count{env:${var.env}} by {pipeline_id}.as_count() > ${var.processor_error_critical}"

  message = <<-EOT
    **Processor errors detected on a Redpanda Connect pipeline.**

    **Pipeline ID:** {{pipeline_id.name}}
    **Error Count:** {{value}}
    **Environment:** ${var.env}

    Data transformation is failing in the pipeline's processor stage.
    Common causes: schema changes, null/unexpected fields, type mismatches.

    **Investigation:**
    1. Check pipeline logs for processor error details
    2. Compare input schema against processor expectations
    3. Check if source schema changed (new columns, type changes)
    4. Review recent pipeline config changes

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:processor-errors"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  evaluation_delay     = 60
  on_missing_data      = "default"
  renotify_interval    = 15
  renotify_occurrences = 10
  renotify_statuses    = ["alert"]
  require_full_window  = false

  monitor_thresholds {
    critical = var.processor_error_critical
  }
}

# ------------------------------------------------------------------------------
# 4. Input Connection Lost
# ------------------------------------------------------------------------------

resource "datadog_monitor" "input_connection_lost" {
  name  = "[Redpanda Connect] ${var.cluster_name} - Input connection lost"
  type  = "query alert"
  query = "min(last_10m):min:redpanda.input_connection_up.count{env:${var.env}} by {pipeline_id} < 1"

  message = <<-EOT
    **Input connection lost on a Redpanda Connect pipeline.**

    **Pipeline ID:** {{pipeline_id.name}}
    **Environment:** ${var.env}

    The pipeline has lost its connection to the input source (database, API, etc.).
    No data is being ingested. The pipeline may auto-reconnect, but sustained
    disconnection means data is being missed.

    **Investigation:**
    1. Check if the source database/service is healthy
    2. Verify credentials haven't expired (IAM roles, passwords)
    3. Check for replication slot issues (PostgreSQL CDC)
    4. Review network connectivity between Redpanda and the source

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:input-connection-lost"])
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
    critical = 1
  }
}

# ------------------------------------------------------------------------------
# 5. Output Connection Lost
# ------------------------------------------------------------------------------

resource "datadog_monitor" "output_connection_lost" {
  name  = "[Redpanda Connect] ${var.cluster_name} - Output connection lost"
  type  = "query alert"
  query = "min(last_10m):min:redpanda.output_connection_up.count{env:${var.env}} by {pipeline_id} < 1"

  message = <<-EOT
    **Output connection lost on a Redpanda Connect pipeline.**

    **Pipeline ID:** {{pipeline_id.name}}
    **Environment:** ${var.env}

    The pipeline has lost its connection to the output target (S3, database, etc.).
    Data is being ingested but cannot be written. Backpressure may cause the
    input to stall.

    **Investigation:**
    1. Check if the output target is reachable (S3, database)
    2. Verify output credentials and IAM permissions
    3. Check for S3 bucket policy changes or DB connection limits
    4. Review pipeline logs for specific connection errors

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:output-connection-lost"])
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
    critical = 1
  }
}

# ------------------------------------------------------------------------------
# 6. High Output Latency
# ------------------------------------------------------------------------------

resource "datadog_monitor" "output_latency" {
  name  = "[Redpanda Connect] ${var.cluster_name} - High output latency"
  type  = "query alert"
  query = "avg(last_15m):avg:redpanda.output_latency_ns.sum{env:${var.env}} by {pipeline_id} > ${var.output_latency_ns_critical}"

  message = <<-EOT
    **Output latency is high on a Redpanda Connect pipeline.**

    **Pipeline ID:** {{pipeline_id.name}}
    **Current Latency:** {{value}} ns
    **Environment:** ${var.env}

    Writes to the output target are taking longer than expected. This could
    indicate throttling, network issues, or resource contention on the target.

    **Investigation:**
    1. Check S3 or database performance metrics
    2. Look for throttling (S3 request rate, DB connection limits)
    3. Check if batch sizes have increased
    4. Review network latency between Redpanda and the target

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:output-latency"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  evaluation_delay     = 60
  on_missing_data      = "default"
  renotify_interval    = 15
  renotify_occurrences = 10
  renotify_statuses    = ["alert"]
  require_full_window  = false

  monitor_thresholds {
    critical = var.output_latency_ns_critical
    warning  = var.output_latency_ns_warning
  }
}

# ------------------------------------------------------------------------------
# 7. HTTP 5xx Errors (API-based pipelines)
# ------------------------------------------------------------------------------

resource "datadog_monitor" "http_5xx_errors" {
  name  = "[Redpanda Connect] ${var.cluster_name} - HTTP 5xx errors"
  type  = "query alert"
  query = "sum(last_15m):sum:redpanda.http_request_code_5xx.count{env:${var.env}} by {pipeline_id}.as_count() > 0"

  message = <<-EOT
    **HTTP 5xx errors detected on a Redpanda Connect pipeline.**

    **Pipeline ID:** {{pipeline_id.name}}
    **Error Count:** {{value}}
    **Environment:** ${var.env}

    An API-based pipeline is receiving server errors from its upstream API.
    The external service may be down or experiencing issues.

    **Investigation:**
    1. Check the upstream API status (Alchemer, etc.)
    2. Review pipeline logs for specific HTTP error details
    3. Check if API credentials or rate limits have changed
    4. Verify network connectivity to the external API

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:http-5xx"])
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

# ------------------------------------------------------------------------------
# 8. Input/Output Imbalance
# ------------------------------------------------------------------------------

resource "datadog_monitor" "input_output_imbalance" {
  name  = "[Redpanda Connect] ${var.cluster_name} - Input/output imbalance"
  type  = "query alert"
  query = "avg(last_30m):(sum:redpanda.input_received.count{env:${var.env}}.as_rate() - sum:redpanda.output_sent.count{env:${var.env}}.as_rate()) > 1000"

  message = <<-EOT
    **Input/output imbalance detected across Redpanda Connect pipelines.**

    **Imbalance Rate:** {{value}} messages/sec
    **Environment:** ${var.env}

    More messages are being received than sent. This indicates backpressure --
    processors are stuck, outputs are slow, or pipelines are dropping messages.

    **Investigation:**
    1. Check which pipeline has the largest gap (dashboard)
    2. Look for processor errors or output errors
    3. Check output latency -- slow writes cause backpressure
    4. Verify processor config hasn't changed

    ${local.notify}
    EOT

  tags     = concat(local.common_tags, ["monitor-type:input-output-imbalance"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  evaluation_delay     = 120
  on_missing_data      = "default"
  renotify_interval    = 30
  renotify_occurrences = 5
  renotify_statuses    = ["alert"]
  require_full_window  = false

  monitor_thresholds {
    critical = 1000
    warning  = 500
  }
}

# terraform/modules/datadog/monitors/alchemer-pipeline/main.tf
#
# Monitors for the Alchemer survey ingestion pipeline.
# Metrics are emitted via HTTP processor branches in the pipeline YAML
# (native metrics backend is not available on Redpanda Cloud).
#
# Reference: DATA-1909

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
    "service:alchemer-pipeline",
    "env:${var.env}",
    "pipeline:alchemer",
    "team:data-engineering",
  ], var.extra_tags)
}

# ------------------------------------------------------------------------------
# 1. Survey fetch/write errors
# ------------------------------------------------------------------------------

resource "datadog_monitor" "survey_errors" {
  name  = "[Alchemer] ${var.display_name} - Survey fetch/write errors detected"
  type  = "metric alert"
  query = "sum(last_1d):sum:redpanda.alchemer.survey_processed{status:error,env:${var.env}} by {survey_id}.as_count() > 0"

  message = <<-EOT
    {{#is_alert}}
    **Alchemer pipeline survey error** on env:${var.env}.

    One or more surveys failed to fetch or write to S3 during the last pipeline run.
    Survey ID: {{survey_id.name}}

    1. Check Redpanda Cloud pipeline logs for the specific error
    2. Verify S3 bucket access and Alchemer API credentials are valid
    3. If transient, the next midnight run will retry automatically

    ${local.notify}
    {{/is_alert}}

    {{#is_recovery}}
    Alchemer pipeline survey errors have cleared. ${local.notify}
    {{/is_recovery}}
  EOT

  tags     = concat(local.common_tags, ["monitor-type:survey-errors"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  include_tags         = true
  notify_no_data       = false
  require_full_window  = false
  evaluation_delay     = 60
  renotify_interval    = 60
  renotify_occurrences = 5
  renotify_statuses    = ["alert"]

  monitor_thresholds {
    critical = 0
  }
}

# ------------------------------------------------------------------------------
# 2. Pipeline did not complete within expected window
# ------------------------------------------------------------------------------

resource "datadog_monitor" "no_completion" {
  name  = "[Alchemer] ${var.display_name} - Pipeline did not complete in last ${var.no_completion_window}"
  type  = "event-v2 alert"
  query = "events(\"source:redpanda_connect pipeline:alchemer env:${var.env} Alchemer Pipeline Complete\").rollup(\"count\").last(\"${var.no_completion_window}\") < 1"

  message = <<-EOT
    {{#is_alert}}
    **Alchemer pipeline did not complete** on env:${var.env}.

    No "Alchemer Pipeline Complete" event received in the last ${var.no_completion_window}.
    The pipeline may have crashed, been manually stopped, or stalled mid-run.

    1. Check Redpanda Cloud UI -- verify pipeline state is "running"
    2. Check pipeline logs for the last error
    3. If stopped, restart from the Redpanda Cloud UI
    4. If stuck, check the Alchemer API rate limit status

    ${local.notify}
    {{/is_alert}}

    {{#is_recovery}}
    Alchemer pipeline completion event received. Pipeline is healthy. ${local.notify}
    {{/is_recovery}}
  EOT

  tags     = concat(local.common_tags, ["monitor-type:no-completion"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  notify_no_data       = false
  require_full_window  = false
  renotify_interval    = 60
  renotify_occurrences = 5
  renotify_statuses    = ["alert"]
}

# ------------------------------------------------------------------------------
# 3. No files written to S3
# ------------------------------------------------------------------------------

resource "datadog_monitor" "no_files_written" {
  name  = "[Alchemer] ${var.display_name} - Surveys discovered but no files written to S3"
  type  = "metric alert"
  query = "sum(last_1d):sum:redpanda.alchemer.files_written{env:${var.env},pipeline:alchemer}.as_count() < 1"

  message = <<-EOT
    {{#is_alert}}
    **Alchemer pipeline: surveys discovered but no files written to S3** on env:${var.env}.

    redpanda.alchemer.surveys_discovered > 0 but redpanda.alchemer.files_written == 0.
    This indicates a silent failure -- the pipeline ran but produced no output.

    1. Check Redpanda Cloud pipeline logs for errors in the survey fan-out phase
    2. Verify S3 bucket permissions and connectivity
    3. Check Alchemer API responses for unexpected empty data sets

    ${local.notify}
    {{/is_alert}}
  EOT

  tags     = concat(local.common_tags, ["monitor-type:no-files-written"])
  priority = var.priority

  draft_status     = "published"
  restricted_roles = [var.admin_role_id]

  include_tags         = true
  notify_no_data       = false
  require_full_window  = false
  evaluation_delay     = 60
  renotify_interval    = 60
  renotify_occurrences = 5
  renotify_statuses    = ["alert"]

  monitor_thresholds {
    critical = 1
  }
}

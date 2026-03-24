# ==============================================================================
# ALCHEMER PIPELINE MONITORS
# ==============================================================================
# Monitors for the hermes-preprod-us-east-1-ctl-dev-alchemer-pipeline.
# Metrics are emitted via HTTP processor branches in the pipeline YAML
# (native metrics backend is not available on Redpanda Cloud managed clusters).
#
# Reference: DATA-1909

locals {
  alchemer_notify = "@slack-data-alerts @data-engineering"
  alchemer_tags = [
    "env:preprod",
    "pipeline:alchemer",
    "team:data-engineering",
    "managed-by:terraform",
  ]
}

# ------------------------------------------------------------------------------
# 1. Survey fetch/write errors
# ------------------------------------------------------------------------------
resource "datadog_monitor" "alchemer_survey_errors" {
  name    = "[Alchemer] Survey fetch/write errors detected"
  type    = "metric alert"
  message = <<-EOT
    {{#is_alert}}
    **Alchemer pipeline survey error** on env:preprod.

    One or more surveys failed to fetch or write to S3 during the last pipeline run.
    Survey ID: {{survey_id.name}}

    1. Check Redpanda Cloud pipeline logs for the specific error
    2. Verify S3 bucket access and Alchemer API credentials are valid
    3. If transient, the next midnight run will retry automatically

    ${local.alchemer_notify}
    {{/is_alert}}

    {{#is_recovery}}
    Alchemer pipeline survey errors have cleared. ${local.alchemer_notify}
    {{/is_recovery}}
  EOT

  query = "sum(last_1d):sum:redpanda.alchemer.survey_processed{status:error,env:preprod} by {survey_id}.as_count() > 0"

  monitor_thresholds {
    critical = 0
  }

  priority         = 3
  draft_status     = "published"
  restricted_roles = [data.datadog_role.admin.id]

  include_tags         = true
  notify_no_data       = false
  require_full_window  = false
  evaluation_delay     = 60
  renotify_interval    = 60
  renotify_occurrences = 5
  renotify_statuses    = ["alert"]

  tags = local.alchemer_tags
}

# ------------------------------------------------------------------------------
# 2. Pipeline did not complete in 26 hours
# ------------------------------------------------------------------------------
resource "datadog_monitor" "alchemer_pipeline_no_completion" {
  name    = "[Alchemer] Pipeline did not complete in last 26 hours"
  type    = "event-v2 alert"
  message = <<-EOT
    {{#is_alert}}
    **Alchemer pipeline did not complete** on env:preprod.

    No "Alchemer Pipeline Complete" event received in the last 26 hours.
    The pipeline may have crashed, been manually stopped, or stalled mid-run.

    1. Check Redpanda Cloud UI -- verify pipeline state is "running"
    2. Check pipeline logs for the last error
    3. If stopped, restart from the Redpanda Cloud UI
    4. If stuck, check the Alchemer API rate limit status

    ${local.alchemer_notify}
    {{/is_alert}}

    {{#is_recovery}}
    Alchemer pipeline completion event received. Pipeline is healthy. ${local.alchemer_notify}
    {{/is_recovery}}
  EOT

  query = "events(\"source:redpanda_connect pipeline:alchemer env:preprod Alchemer Pipeline Complete\").rollup(\"count\").last(\"26h\") < 1"

  priority         = 3
  draft_status     = "published"
  restricted_roles = [data.datadog_role.admin.id]

  notify_no_data       = false
  require_full_window  = false
  renotify_interval    = 60
  renotify_occurrences = 5
  renotify_statuses    = ["alert"]

  tags = local.alchemer_tags
}

# ------------------------------------------------------------------------------
# 3. No files written to S3
# ------------------------------------------------------------------------------
resource "datadog_monitor" "alchemer_no_files_written" {
  name    = "[Alchemer] Surveys discovered but no files written to S3"
  type    = "metric alert"
  message = <<-EOT
    {{#is_alert}}
    **Alchemer pipeline: surveys discovered but no files written to S3** on env:preprod.

    redpanda.alchemer.surveys_discovered > 0 but redpanda.alchemer.files_written == 0.
    This indicates a silent failure -- the pipeline ran but produced no output.

    1. Check Redpanda Cloud pipeline logs for errors in the survey fan-out phase
    2. Verify S3 bucket permissions and connectivity
    3. Check Alchemer API responses for unexpected empty data sets

    ${local.alchemer_notify}
    {{/is_alert}}
  EOT

  query = "sum(last_1d):sum:redpanda.alchemer.files_written{env:preprod,pipeline:alchemer}.as_count() < 1"

  monitor_thresholds {
    critical = 1
  }

  priority         = 3
  draft_status     = "published"
  restricted_roles = [data.datadog_role.admin.id]

  include_tags         = true
  notify_no_data       = false
  require_full_window  = false
  evaluation_delay     = 60
  renotify_interval    = 60
  renotify_occurrences = 5
  renotify_statuses    = ["alert"]

  tags = local.alchemer_tags
}

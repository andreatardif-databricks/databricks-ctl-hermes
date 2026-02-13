# ==============================================================================
# DATADOG LOG FORWARDING
# ==============================================================================
# Subscription filters and Lambda permissions connecting CloudWatch log groups
# to the Datadog Forwarder Lambda.
#
# Architecture decision: ADR-0008
# Prerequisite: the Datadog Forwarder Lambda must exist before applying.
# It's deployed via terraform-root-modules (essential module).
# This module manages only the subscription filters and invoke permissions.
#
# All resources are conditional on var.datadog_forwarder_name being set.

locals {
  forward_logs = var.datadog_forwarder_name != ""
}

data "aws_lambda_function" "datadog_forwarder" {
  count         = local.forward_logs ? 1 : 0
  function_name = var.datadog_forwarder_name
}

# ==============================================================================
# ACCESS LOG FORWARDING (one per stage)
# ==============================================================================

resource "aws_lambda_permission" "datadog_access_logs" {
  for_each = local.forward_logs ? aws_cloudwatch_log_group.api_gateway : {}

  statement_id  = "AllowCloudWatchInvoke-${var.api_name}-${each.key}-access"
  action        = "lambda:InvokeFunction"
  function_name = data.aws_lambda_function.datadog_forwarder[0].function_name
  principal     = "logs.amazonaws.com"
  source_arn    = "${each.value.arn}:*"
}

resource "aws_cloudwatch_log_subscription_filter" "datadog_access_logs" {
  for_each = local.forward_logs ? aws_cloudwatch_log_group.api_gateway : {}

  name            = "${var.api_name}-${each.key}-access-to-datadog"
  log_group_name  = each.value.name
  filter_pattern  = ""
  destination_arn = data.aws_lambda_function.datadog_forwarder[0].arn

  depends_on = [aws_lambda_permission.datadog_access_logs]
}

# ==============================================================================
# EXECUTION LOG FORWARDING (one per stage with logging enabled)
# ==============================================================================

resource "aws_lambda_permission" "datadog_execution_logs" {
  for_each = local.forward_logs ? aws_cloudwatch_log_group.execution_logs : {}

  statement_id  = "AllowCloudWatchInvoke-${var.api_name}-${each.key}-execution"
  action        = "lambda:InvokeFunction"
  function_name = data.aws_lambda_function.datadog_forwarder[0].function_name
  principal     = "logs.amazonaws.com"
  source_arn    = "${each.value.arn}:*"
}

resource "aws_cloudwatch_log_subscription_filter" "datadog_execution_logs" {
  for_each = local.forward_logs ? aws_cloudwatch_log_group.execution_logs : {}

  name            = "${var.api_name}-${each.key}-execution-to-datadog"
  log_group_name  = each.value.name
  filter_pattern  = ""
  destination_arn = data.aws_lambda_function.datadog_forwarder[0].arn

  depends_on = [aws_lambda_permission.datadog_execution_logs]
}

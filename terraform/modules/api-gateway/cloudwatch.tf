# ==============================================================================
# CLOUDWATCH LOG GROUPS
# ==============================================================================

# Access log groups (one per stage)
resource "aws_cloudwatch_log_group" "api_gateway" {
  for_each = var.stages

  name              = "/aws/apigateway/${var.api_name}/${each.key}"
  retention_in_days = 3

  tags = merge(var.common_tags, {
    Name              = "${var.api_name}-${each.key}-access-logs"
    dd_custom_sources = "apigateway"
    dd_custom_tags    = "service:${var.api_name}"
  })
}

# Execution log groups (one per stage with logging enabled)
# Pre-creating these so we control retention. API Gateway auto-creates them
# with this naming convention: API-Gateway-Execution-Logs_{rest-api-id}/{stage}
resource "aws_cloudwatch_log_group" "execution_logs" {
  for_each = {
    for stage_name, stage in var.stages : stage_name => stage
    if stage.logging_level != "OFF"
  }

  name              = "API-Gateway-Execution-Logs_${aws_api_gateway_rest_api.this.id}/${each.key}"
  retention_in_days = 3

  tags = merge(var.common_tags, {
    Name              = "${var.api_name}-${each.key}-execution-logs"
    dd_custom_sources = "apigateway"
    dd_custom_tags    = "service:${var.api_name}"
  })
}

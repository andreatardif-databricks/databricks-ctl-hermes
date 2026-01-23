# ==============================================================================
# CLOUDWATCH LOG GROUPS
# ==============================================================================
# CloudWatch log groups for API Gateway access logs (one per stage)

resource "aws_cloudwatch_log_group" "api_gateway" {
  for_each = var.stages

  name              = "/aws/apigateway/${var.api_name}/${each.key}"
  retention_in_days = 30

  tags = merge(var.common_tags, {
    Name = "${var.api_name}-${each.key}-logs"
  })
}

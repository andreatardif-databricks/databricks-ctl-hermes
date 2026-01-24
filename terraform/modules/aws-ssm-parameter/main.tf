# ==============================================================================
# AWS SSM PARAMETER MODULE
# ==============================================================================
# Creates and manages parameters in AWS Systems Manager Parameter Store

resource "aws_ssm_parameter" "this" {
  name        = var.parameter_name
  description = var.parameter_description
  type        = var.parameter_type
  value       = var.parameter_value
  tier        = var.parameter_tier

  tags = merge(var.common_tags, var.parameter_tags)
}

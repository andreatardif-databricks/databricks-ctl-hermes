# ==============================================================================
# AWS SSM PARAMETER MODULE - OUTPUTS
# ==============================================================================

output "parameter_arn" {
  description = "ARN of the SSM parameter"
  value       = aws_ssm_parameter.this.arn
}

output "parameter_name" {
  description = "Name of the SSM parameter"
  value       = aws_ssm_parameter.this.name
}

output "parameter_value" {
  description = "Value of the SSM parameter"
  value       = aws_ssm_parameter.this.value
  sensitive   = true
}

output "parameter_version" {
  description = "Version of the SSM parameter"
  value       = aws_ssm_parameter.this.version
}

output "parameter_type" {
  description = "Type of the SSM parameter"
  value       = aws_ssm_parameter.this.type
}

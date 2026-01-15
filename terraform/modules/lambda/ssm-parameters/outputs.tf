# ==============================================================================
# SSM PARAMETERS MODULE - OUTPUTS
# ==============================================================================

output "parameter_arns" {
  description = "List of SSM parameter ARNs"
  value       = [for p in aws_ssm_parameter.this : p.arn]
}

output "parameter_names" {
  description = "List of SSM parameter names"
  value       = [for p in aws_ssm_parameter.this : p.name]
}

output "parameters_by_index" {
  description = "Map of parameter ARNs by index (for dependency references)"
  value       = { for idx, p in aws_ssm_parameter.this : idx => p.arn }
}

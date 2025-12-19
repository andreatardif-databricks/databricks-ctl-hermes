# ==============================================================================
# SECURITY GROUP OUTPUTS
# ==============================================================================

output "security_group_id" {
  description = "ID of the security group (created or existing)"
  value       = local.security_group_id
}

output "security_group_arn" {
  description = "ARN of the security group (only available in create mode)"
  value       = length(aws_security_group.this) > 0 ? aws_security_group.this[0].arn : null
}

output "security_group_name" {
  description = "Name of the security group (only available in create mode)"
  value       = length(aws_security_group.this) > 0 ? aws_security_group.this[0].name : null
}

output "vpc_id" {
  description = "VPC ID where the security group was created (only available in create mode)"
  value       = length(aws_security_group.this) > 0 ? aws_security_group.this[0].vpc_id : null
}

output "rules_only_mode" {
  description = "Whether the module is running in rules-only mode (using existing security group)"
  value       = local.rules_only_mode
}

# ==============================================================================
# OUTPUTS
# ==============================================================================

output "instance_profile_arn" {
  description = "ARN of the registered Databricks instance profile"
  value       = databricks_instance_profile.this.instance_profile_arn
}

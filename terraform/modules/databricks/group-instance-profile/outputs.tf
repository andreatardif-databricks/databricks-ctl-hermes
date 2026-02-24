# ==============================================================================
# OUTPUTS
# ==============================================================================

output "id" {
  description = "The ID of the group instance profile attachment"
  value       = databricks_group_instance_profile.this.id
}

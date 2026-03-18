# ==============================================================================
# OUTPUTS
# ==============================================================================

output "workspace_info" {
  description = "Workspace connection details"
  sensitive   = true
  value = {
    workspace_name = local.workspace_name
    host           = local.databricks_host
    region         = local.region
  }
}

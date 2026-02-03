locals {
  # Parse workspace configuration YAML
  workspace_vars = yamldecode(file("${path.module}/workspace-vars.yaml"))

  # Construct endpoint URLs
  databricks_base_url             = "https://${local.workspace_vars.databricks_host}"
  texter_simulator_endpoint_url   = "${local.databricks_base_url}/serving-endpoints/texter_simulator_llm_v2/invocations"
  message_monitoring_endpoint_url = "${local.databricks_base_url}/serving-endpoints/message_monitoring_llm/invocations"
}

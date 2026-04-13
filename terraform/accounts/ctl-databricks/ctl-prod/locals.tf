locals {
  # Construct endpoint URLs
  databricks_base_url = "https://${var.databricks_host}"
  # texter_simulator migrated from the provisioned-throughput texter_simulator_llm_v2
  # endpoint to the pay-per-token databricks-meta-llama-3-3-70b-instruct endpoint (DATA-1976).
  texter_simulator_endpoint_url = "${local.databricks_base_url}/serving-endpoints/databricks-meta-llama-3-3-70b-instruct/invocations"
  # summary already uses the pay-per-token databricks-claude-haiku-4-5 endpoint.
  # Migrated into Hermes in DATA-1976 alongside texter_simulator so the URL can
  # be managed here. Note: Wakanda's SSM param currently holds a stale value
  # pointing at texter_simulator_llm_v2 — the import + apply fixes that too.
  summary_endpoint_url            = "${local.databricks_base_url}/serving-endpoints/databricks-claude-haiku-4-5/invocations"
  message_monitoring_endpoint_url = "${local.databricks_base_url}/serving-endpoints/message_monitoring_llm/invocations"
}

# ==============================================================================
# CONVOSIM LEGACY RESOURCES (CTL-PROD)
# ==============================================================================
# Remaining resource from the legacy ConvoSim Lambda stack (DATA-2094).
# The OBO token secret is removed in part 3 once the service principal
# destroy (this PR) has been applied.
# ==============================================================================

module "texter_simulator_obo_token_secret" {
  source = "../../../modules/aws-secret-manager"

  secret_name        = "${var.workspace}/api/v2/texter_simulator/service-principal-token"
  secret_description = "OBO token for texter_simulator_llm_v2 serving endpoint in ${var.workspace}"
  secret_value       = "placeholder" # Will be updated by service principal module

  recovery_window_days  = 30
  ignore_secret_changes = true # Token is managed by Databricks service principal module

  purpose_tag = "serving-endpoint-auth"
  common_tags = var.common_tags
}

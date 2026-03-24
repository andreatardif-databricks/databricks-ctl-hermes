# ==============================================================================
# SECRETS MANAGER - PLATFORMDB TEST
# ==============================================================================

# Placeholder secret for Redpanda synthetic pipeline DSN.
# The actual value (DSN string) is populated by the setup-db-user GHA workflow
# when creating the pipeline_rw_native user.
module "redpanda_synthetic_dsn" {
  source = "../../../modules/aws-secret-manager"

  secret_name           = "${var.project_name}-${var.environment}-redpanda-synthetic-dsn"
  secret_description    = "DSN for Redpanda Connect sql_insert to write synthetic data to platformdb-test"
  secret_value          = "PLACEHOLDER -- run setup-db-user workflow with pipeline_rw_native to populate"
  ignore_secret_changes = true
  purpose_tag           = "redpanda-synthetic-pipeline"
  common_tags           = var.common_tags
}

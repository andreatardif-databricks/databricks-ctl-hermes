# ==============================================================================
# REDPANDA CLOUD API CREDENTIALS
# ==============================================================================
# Creates AWS Secrets Manager secret for Redpanda Cloud API credentials
# Secret value should be manually updated in AWS Console after creation
# Expected format: {"REDPANDA_CLIENT_ID": "rpk_xxx", "REDPANDA_CLIENT_SECRET": "secret_xxx"}

module "redpanda_cloud_api_credentials" {
  source = "../../modules/aws-secret-manager"

  secret_name        = "${var.project_name}-${var.environment}-redpanda-terraform-application-id"
  secret_description = "Redpanda Cloud API credentials for CDC pipeline provisioning"

  # Placeholder value - MUST be manually updated in AWS Console with actual credentials
  secret_value = jsonencode({
    REDPANDA_CLIENT_ID     = "PLACEHOLDER_UPDATE_IN_AWS_CONSOLE"
    REDPANDA_CLIENT_SECRET = "PLACEHOLDER_UPDATE_IN_AWS_CONSOLE"
  })

  # Ignore changes after creation so manual updates in AWS won't be overwritten
  ignore_secret_changes = true

  recovery_window_days = 30

  purpose_tag = "redpanda-cloud-api"

  common_tags = merge(local.common_tags, {
    Component = "redpanda-cdc"
    Purpose   = "cloud-api-credentials"
    ManagedBy = "terraform"
  })
}

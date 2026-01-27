# ==============================================================================
# REDPANDA SECRETS MANAGEMENT
# ==============================================================================
# Read Redpanda Cloud API credentials from AWS Secrets Manager

# ------------------------------------------------------------------------------
# Redpanda Cloud API Credentials
# ------------------------------------------------------------------------------
# These credentials must be manually created in Redpanda Cloud Console first
# Then stored in AWS Secrets Manager

data "aws_secretsmanager_secret" "redpanda_api_credentials" {
  name = "redpanda/cloud/api-credentials"
}

data "aws_secretsmanager_secret_version" "redpanda_api_credentials" {
  secret_id = data.aws_secretsmanager_secret.redpanda_api_credentials.id
}

locals {
  # Parse JSON secret
  redpanda_api_creds = jsondecode(data.aws_secretsmanager_secret_version.redpanda_api_credentials.secret_string)
  
  # Extract credentials
  redpanda_client_id     = local.redpanda_api_creds.client_id
  redpanda_client_secret = local.redpanda_api_creds.client_secret
}

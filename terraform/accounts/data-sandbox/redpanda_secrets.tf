# ==============================================================================
# REDPANDA SECRETS MANAGEMENT
# ==============================================================================
# Read Redpanda Cloud API credentials from AWS Secrets Manager
# Secret name: redpanda/cloud/api-credentials
# Secret format: {"REDPANDA_CLIENT_ID": "rpk_xxx", "REDPANDA_CLIENT_SECRET": "secret_xxx"}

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
  redpanda_client_id     = local.redpanda_api_creds.REDPANDA_CLIENT_ID
  redpanda_client_secret = local.redpanda_api_creds.REDPANDA_CLIENT_SECRET
}

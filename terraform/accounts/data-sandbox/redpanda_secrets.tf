# ==============================================================================
# REDPANDA SECRETS MANAGEMENT
# ==============================================================================
# 從 AWS Secrets Manager 讀取 Redpanda Cloud API credentials

# ------------------------------------------------------------------------------
# Redpanda Cloud API Credentials
# ------------------------------------------------------------------------------
# 這些 credentials 必須先在 Redpanda Cloud Console 手動建立
# 然後儲存到 AWS Secrets Manager

data "aws_secretsmanager_secret" "redpanda_api_credentials" {
  name = "redpanda/cloud/api-credentials"
}

data "aws_secretsmanager_secret_version" "redpanda_api_credentials" {
  secret_id = data.aws_secretsmanager_secret.redpanda_api_credentials.id
}

locals {
  # 解析 JSON secret
  redpanda_api_creds = jsondecode(data.aws_secretsmanager_secret_version.redpanda_api_credentials.secret_string)
  
  # 提取 credentials
  redpanda_client_id     = local.redpanda_api_creds.client_id
  redpanda_client_secret = local.redpanda_api_creds.client_secret
}

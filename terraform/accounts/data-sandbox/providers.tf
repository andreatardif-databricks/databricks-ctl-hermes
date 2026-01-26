provider "aws" {
  region = var.aws_region
  default_tags {
    tags = var.common_tags
  }
}

# ==============================================================================
# REDPANDA CLOUD PROVIDER
# ==============================================================================
# 選項 1：從 AWS Secrets Manager 讀取（推薦，需要先建立 redpanda_secrets.tf）
# provider "redpanda" {
#   client_id     = local.redpanda_client_id
#   client_secret = local.redpanda_client_secret
# }

# 選項 2：從 terraform.tfvars 讀取（簡單快速）
provider "redpanda" {
  client_id     = var.redpanda_client_id
  client_secret = var.redpanda_client_secret
}

# 選項 3：從環境變數讀取
# export REDPANDA_CLIENT_ID="rpk_xxx"
# export REDPANDA_CLIENT_SECRET="secret_xxx"
# provider "redpanda" {}

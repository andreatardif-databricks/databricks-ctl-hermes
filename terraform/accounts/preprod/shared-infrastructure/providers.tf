terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
    redpanda = {
      source  = "redpanda-data/redpanda"
      version = "~> 1.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = var.common_tags
  }
}

provider "cloudflare" {
  api_token = local.cloudflare_api_token
}

# ==============================================================================
# REDPANDA CLOUD PROVIDER
# ==============================================================================
# Reads credentials from AWS Secrets Manager secret: redpanda/cloud/api-credentials
# Secret format: {"REDPANDA_CLIENT_ID": "rpk_xxx", "REDPANDA_CLIENT_SECRET": "secret_xxx"}
provider "redpanda" {
  client_id     = local.redpanda_client_id
  client_secret = local.redpanda_client_secret
}

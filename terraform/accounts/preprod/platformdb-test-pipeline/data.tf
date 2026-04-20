# ==============================================================================
# DATA SOURCES
# ==============================================================================

# AWS Account Information
data "aws_caller_identity" "current" {}

# Read shared infrastructure outputs
data "terraform_remote_state" "shared_infrastructure" {
  backend = "s3"

  config = {
    bucket = "hermes-preprod-terraform-state"
    key    = "accounts/preprod/redpanda/terraform.tfstate"
    region = "us-east-1"
  }
}

# Read platformdb-test outputs (for cluster resource ID)
data "terraform_remote_state" "platformdb_test" {
  backend = "s3"

  config = {
    bucket = "hermes-preprod-terraform-state"
    key    = "accounts/preprod/platformdb-test/terraform.tfstate"
    region = "us-east-1"
  }
}

# Read Redpanda Cloud API credentials from AWS Secrets Manager
data "aws_secretsmanager_secret" "redpanda_credentials" {
  name = "redpanda/cloud/api-credentials"
}

data "aws_secretsmanager_secret_version" "redpanda_credentials" {
  secret_id = data.aws_secretsmanager_secret.redpanda_credentials.id
}

# ==============================================================================
# LOCALS
# ==============================================================================

locals {
  # Parse Redpanda credentials from Secrets Manager
  redpanda_credentials   = jsondecode(data.aws_secretsmanager_secret_version.redpanda_credentials.secret_string)
  redpanda_client_id     = local.redpanda_credentials["REDPANDA_CLIENT_ID"]
  redpanda_client_secret = local.redpanda_credentials["REDPANDA_CLIENT_SECRET"]

  # Shared infrastructure outputs
  redpanda_cluster_id        = data.terraform_remote_state.shared_infrastructure.outputs.redpanda_cluster_id
  redpanda_cluster_api_url   = data.terraform_remote_state.shared_infrastructure.outputs.redpanda_cluster_api_url
  redpanda_resource_group_id = data.terraform_remote_state.shared_infrastructure.outputs.redpanda_resource_group_id
}

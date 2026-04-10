data "aws_caller_identity" "current" {}

data "terraform_remote_state" "shared_infrastructure" {
  backend = "s3"

  config = {
    bucket = "hermes-preprod-terraform-state"
    key    = "accounts/preprod/redpanda/terraform.tfstate"
    region = "us-east-1"
  }
}

data "aws_secretsmanager_secret" "redpanda_credentials" {
  name = "redpanda/cloud/api-credentials"
}

data "aws_secretsmanager_secret_version" "redpanda_credentials" {
  secret_id = data.aws_secretsmanager_secret.redpanda_credentials.id
}

locals {
  redpanda_credentials   = jsondecode(data.aws_secretsmanager_secret_version.redpanda_credentials.secret_string)
  redpanda_client_id     = local.redpanda_credentials["REDPANDA_CLIENT_ID"]
  redpanda_client_secret = local.redpanda_credentials["REDPANDA_CLIENT_SECRET"]

  redpanda_cluster_id        = data.terraform_remote_state.shared_infrastructure.outputs.redpanda_cluster_id
  redpanda_cluster_api_url   = data.terraform_remote_state.shared_infrastructure.outputs.redpanda_cluster_api_url
  redpanda_resource_group_id = data.terraform_remote_state.shared_infrastructure.outputs.redpanda_resource_group_id
}

# ==============================================================================
# DATA SOURCES
# ==============================================================================

# AWS Account Information
data "aws_caller_identity" "current" {}

# Read shared infrastructure outputs (for Redpanda cluster ID)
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

data "aws_rds_cluster" "platformdb_test" {
  cluster_identifier = "hermes-platformdb-test"
}

# ==============================================================================
# LOCALS
# ==============================================================================

locals {
  redpanda_cluster_id                = data.terraform_remote_state.shared_infrastructure.outputs.redpanda_cluster_id
  redpanda_connect_pipeline_role_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/redpanda-${local.redpanda_cluster_id}-redpanda-connect-pipeline"
}

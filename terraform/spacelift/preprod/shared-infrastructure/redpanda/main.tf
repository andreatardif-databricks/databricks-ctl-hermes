terraform {
  required_version = ">= 1.0"

  required_providers {
    spacelift = {
      source  = "spacelift-io/spacelift"
      version = "~> 1.0"
    }
  }

  backend "s3" {
    bucket = "hermes-shared-infra-terraform-state"
    key    = "spacelift/preprod/redpanda/terraform.tfstate"
    region = "us-east-1"
  }
}

# Spacelift provider - credentials via environment variables:
# SPACELIFT_API_KEY_ID and SPACELIFT_API_KEY_SECRET
#
# To fetch from Secrets Manager, run (after aws sso login):
# export SPACELIFT_API_KEY_ID=$(aws secretsmanager get-secret-value --secret-id spacelift-data-eng-api-keys --query SecretString --output text | jq -r .SPACELIFT_API_KEY_ID)
# export SPACELIFT_API_KEY_SECRET=$(aws secretsmanager get-secret-value --secret-id spacelift-data-eng-api-keys --query SecretString --output text | jq -r .SPACELIFT_API_KEY_SECRET)
provider "spacelift" {
  api_key_endpoint = "https://crisistextline.app.spacelift.io"
}

module "stack" {
  source = "../../../../modules/spacelift/stack"

  name         = var.stack_name
  description  = var.stack_description
  space_id     = var.space_id
  repository   = var.repository
  branch       = var.branch
  project_root = var.project_root

  autodeploy        = var.autodeploy
  terraform_version = var.terraform_version
  worker_pool_id    = var.worker_pool_id
  manage_state      = var.manage_state
  labels            = var.labels

  aws_integration = {
    enabled          = var.create_aws_integration
    role_arn         = var.aws_role_arn
    duration_seconds = 3600 # 1 hour (Spacelift max for assumed roles) - BYOC ops take ~50 min
  }
}

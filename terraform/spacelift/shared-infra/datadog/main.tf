terraform {
  required_version = ">= 1.0"

  required_providers {
    spacelift = {
      source  = "spacelift-io/spacelift"
      version = "~> 1.0"
    }
  }

  backend "s3" {
    bucket  = "hermes-shared-infra-terraform-state"
    key     = "spacelift/shared-infra/datadog/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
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

# ==============================================================================
# DATADOG SPACELIFT STACK
# ==============================================================================

module "datadog_stack" {
  source = "../../../modules/spacelift/stack"

  name         = var.stack_name
  description  = var.stack_description
  space_id     = var.space_id
  repository   = var.repository
  branch       = var.branch
  project_root = var.project_root

  autodeploy        = var.autodeploy
  terraform_version = var.terraform_version
  worker_pool_id    = var.worker_pool_id
  labels            = var.labels

  aws_integration = {
    enabled  = var.create_aws_integration
    role_arn = var.aws_role_arn
  }

  # Datadog credentials - only set if values are provided
  environment_variables = merge(
    var.datadog_api_key != "" ? {
      DD_API_KEY = {
        value     = var.datadog_api_key
        sensitive = true
      }
    } : {},
    var.datadog_app_key != "" ? {
      DD_APP_KEY = {
        value     = var.datadog_app_key
        sensitive = true
      }
    } : {}
  )
}

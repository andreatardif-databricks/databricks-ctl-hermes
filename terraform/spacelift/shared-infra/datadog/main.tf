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
}

# ==============================================================================
# DATADOG CREDENTIALS CONTEXT
# ==============================================================================
# Context for Datadog API credentials. The context is created by terraform,
# but the actual DD_API_KEY and DD_APP_KEY values must be set manually in
# Spacelift UI after creation (to avoid storing secrets in state).

resource "spacelift_context" "datadog" {
  name        = "datadog-credentials"
  description = "Datadog API credentials (DD_API_KEY, DD_APP_KEY)"
  space_id    = var.space_id
  labels      = ["datadog", "credentials"]
}

resource "spacelift_context_attachment" "datadog" {
  context_id = spacelift_context.datadog.id
  stack_id   = module.datadog_stack.stack_id
  priority   = 0
}

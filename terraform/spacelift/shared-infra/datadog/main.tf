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

# Data source to get the Spacelift space
data "spacelift_space" "hermes" {
  space_id = var.space_id
}

# Create the Spacelift stack for Datadog configuration
resource "spacelift_stack" "datadog" {
  name        = var.stack_name
  space_id    = data.spacelift_space.hermes.id
  description = var.stack_description

  # VCS settings
  repository   = var.repository
  branch       = var.branch
  project_root = var.project_root

  # Administrative settings
  administrative = false
  autodeploy     = var.autodeploy

  # Use OpenTofu
  terraform_workflow_tool = "OPEN_TOFU"
  terraform_version       = var.terraform_version

  # Worker pool
  worker_pool_id = var.worker_pool_id

  # Don't manage state in Spacelift (we use S3)
  manage_state = false

  # Labels for organization
  labels = var.labels
}

# AWS integration for S3 state access
# Uses shared-infra account role to read/write state bucket
resource "spacelift_aws_integration" "datadog" {
  count = var.create_aws_integration ? 1 : 0

  name     = "${var.stack_name}-aws-integration"
  space_id = data.spacelift_space.hermes.id

  role_arn = var.aws_role_arn
}

resource "spacelift_aws_integration_attachment" "datadog" {
  count = var.create_aws_integration ? 1 : 0

  integration_id = spacelift_aws_integration.datadog[0].id
  stack_id       = spacelift_stack.datadog.id
  read           = true
  write          = true
}

# Datadog API credentials - stored as environment variables
# These are sensitive and should be fetched from Secrets Manager or set in Spacelift UI
# Only created if values are provided via TF_VAR_datadog_api_key and TF_VAR_datadog_app_key
resource "spacelift_environment_variable" "dd_api_key" {
  count = var.datadog_api_key != "" ? 1 : 0

  stack_id   = spacelift_stack.datadog.id
  name       = "DD_API_KEY"
  value      = var.datadog_api_key
  write_only = true # Sensitive - don't show in logs
}

resource "spacelift_environment_variable" "dd_app_key" {
  count = var.datadog_app_key != "" ? 1 : 0

  stack_id   = spacelift_stack.datadog.id
  name       = "DD_APP_KEY"
  value      = var.datadog_app_key
  write_only = true # Sensitive - don't show in logs
}

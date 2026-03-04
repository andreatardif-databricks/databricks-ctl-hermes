# terraform/spacelift/us-staging/ctl-stage/main.tf
terraform {
  required_version = ">= 1.0"

  required_providers {
    spacelift = {
      source  = "spacelift-io/spacelift"
      version = "~> 1.0"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket = "hermes-shared-infra-terraform-state"
    key    = "spacelift/us-staging/ctl-stage/terraform.tfstate"
    region = "us-east-1"
  }
}

# Spacelift provider configuration
# Credentials must be set via environment variables:
# SPACELIFT_API_KEY_ID and SPACELIFT_API_KEY_SECRET
#
# To fetch from Secrets Manager, run (after aws sso login):
# export SPACELIFT_API_KEY_ID=$(aws secretsmanager get-secret-value --secret-id spacelift-data-eng-api-keys --query SecretString --output text | jq -r .SPACELIFT_API_KEY_ID)
# export SPACELIFT_API_KEY_SECRET=$(aws secretsmanager get-secret-value --secret-id spacelift-data-eng-api-keys --query SecretString --output text | jq -r .SPACELIFT_API_KEY_SECRET)
provider "spacelift" {
  api_key_endpoint = "https://crisistextline.app.spacelift.io"
  # api_key_id and api_key_secret are read from environment variables
}

# Data source to get the Spacelift space by id
data "spacelift_space" "hermes" {
  space_id = var.space_id
}

# Create the Spacelift stack for the us-staging/ctl-stage workspace
resource "spacelift_stack" "ctl_stage" {
  name        = var.stack_name
  space_id    = data.spacelift_space.hermes.id
  description = var.stack_description

  # VCS settings
  repository   = var.repository
  branch       = var.branch
  project_root = var.project_root

  # Track changes to shared modules and VPC module
  additional_project_globs = [
    "terraform/modules/**"
  ]

  # Administrative settings
  administrative = false
  autodeploy     = var.autodeploy

  # Terraform settings
  terraform_version = var.terraform_version

  # Worker pool (optional - uses public worker pool by default)
  worker_pool_id = var.worker_pool_id

  # If true, Spacelift will manage the Terraform state for this stack
  manage_state = var.manage_state

  # Use OpenTofu as the workflow tool
  terraform_workflow_tool = "OPEN_TOFU"

  # Labels for organization
  labels = var.labels
}

# AWS integration for us-staging account
resource "spacelift_aws_integration" "us_staging" {
  count = var.create_aws_integration ? 1 : 0

  name     = "${var.stack_name}-us-staging-integration"
  space_id = data.spacelift_space.hermes.id

  # Role ARN that Spacelift will assume in us-staging account
  role_arn = var.aws_role_arn
}

# Attach the us-staging AWS integration to the stack
resource "spacelift_aws_integration_attachment" "us_staging" {
  count = var.create_aws_integration ? 1 : 0

  integration_id = spacelift_aws_integration.us_staging[0].id
  stack_id       = spacelift_stack.ctl_stage.id
  read           = true
  write          = true
}

# AWS integration for ctl-databricks account (to read secrets)
resource "spacelift_aws_integration" "ctl_databricks" {
  count = var.create_ctl_databricks_integration ? 1 : 0

  name     = "${var.stack_name}-ctl-databricks-integration"
  space_id = data.spacelift_space.hermes.id

  # Role ARN that Spacelift will assume in ctl-databricks account
  role_arn = var.ctl_databricks_role_arn
}

# Attach the ctl-databricks AWS integration to the stack
# Note: Only one integration per stack can have read=true and write=true.
# The us_staging integration is the primary one with read/write access.
# This integration attachment has no default read/write - it's used for
# cross-account assume-role operations in the Terraform code itself.
resource "spacelift_aws_integration_attachment" "ctl_databricks" {
  count = var.create_ctl_databricks_integration ? 1 : 0

  integration_id = spacelift_aws_integration.ctl_databricks[0].id
  stack_id       = spacelift_stack.ctl_stage.id
  read           = false
  write          = false
}

# Stack dependency on shared-infrastructure
resource "spacelift_stack_dependency" "shared_infrastructure" {
  stack_id            = spacelift_stack.ctl_stage.id
  depends_on_stack_id = var.shared_infrastructure_stack_id
}

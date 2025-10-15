terraform {
  required_version = ">= 1.0"

  required_providers {
    spacelift = {
      source  = "spacelift-io/spacelift"
      version = "~> 1.0"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    bucket = "hermes-ctl-databricks-terraform-state"
    key    = "spacelift/wakanda/terraform.tfstate"
    region = "us-east-1"
  }
}

# Spacelift provider configuration
# Credentials must be set via environment variables:
# SPACELIFT_API_KEY_ID and SPACELIFT_API_KEY_SECRET

# The issue is that Terraform/OpenTofu can't use data sources
# to configure providers - it's a chicken-and-egg problem.
# Provider configuration happens before data sources are evaluated.

#
# To fetch from Secrets Manager, run (after aws sso login):
# export SPACELIFT_API_KEY_ID=$(aws secretsmanager get-secret-value --secret-id spacelift-data-eng-api-keys --query SecretString --output text | jq -r .SPACELIFT_API_KEY_ID)
# export SPACELIFT_API_KEY_SECRET=$(aws secretsmanager get-secret-value --secret-id spacelift-data-eng-api-keys --query SecretString --output text | jq -r .SPACELIFT_API_KEY_SECRET)
provider "spacelift" {
  api_key_endpoint = "https://crisistextline.app.spacelift.io"
  # api_key_id and api_key_secret are read from environment variables
}

# Data source to get the Spacelift space by id
data "spacelift_space" "wakanda" {
  space_id = var.space_id
}

# Create the Spacelift stack for the wakanda repository
resource "spacelift_stack" "wakanda" {
  name        = var.stack_name
  space_id    = data.spacelift_space.wakanda.id
  description = var.stack_description

  # VCS settings
  repository   = var.repository
  branch       = var.branch
  project_root = var.project_root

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

# AWS integration for the stack
resource "spacelift_aws_integration" "wakanda" {
  count = var.create_aws_integration ? 1 : 0

  name     = "${var.stack_name}-aws-integration"
  space_id = data.spacelift_space.wakanda.id

  # Role ARN that Spacelift will assume
  role_arn = var.aws_role_arn
}

# Attach the AWS integration to the stack
resource "spacelift_aws_integration_attachment" "wakanda" {
  count = var.create_aws_integration ? 1 : 0

  integration_id = spacelift_aws_integration.wakanda[0].id
  stack_id       = spacelift_stack.wakanda.id
  read           = true
  write          = true
}

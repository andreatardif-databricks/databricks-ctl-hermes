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
    bucket = "hermes-data-sandbox-terraform-state"
    key    = "spacelift/data-sandbox/terraform.tfstate"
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

# Data source to get the space ID by name
data "spacelift_spaces" "all" {}

locals {
  dataeng_space_id = [for space in data.spacelift_spaces.all.spaces : space.space_id if space.name == "DataEng"][0]
}

# Create the Spacelift stack for the hermes repository
resource "spacelift_stack" "hermes" {
  name        = var.stack_name
  space_id    = local.dataeng_space_id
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

  # Labels for organization
  labels = var.labels
}

# AWS integration for the stack
resource "spacelift_aws_integration" "hermes" {
  count = var.create_aws_integration ? 1 : 0

  name     = "${var.stack_name}-aws-integration"
  space_id = local.dataeng_space_id

  # Role ARN that Spacelift will assume
  role_arn                       = var.aws_role_arn
  generate_credentials_in_worker = true
}

# Attach the AWS integration to the stack
resource "spacelift_aws_integration_attachment" "hermes" {
  count = var.create_aws_integration ? 1 : 0

  integration_id = spacelift_aws_integration.hermes[0].id
  stack_id       = spacelift_stack.hermes.id
  read           = true
  write          = true
}

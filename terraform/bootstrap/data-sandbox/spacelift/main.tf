terraform {
  required_version = ">= 1.0"

  required_providers {
    spacelift = {
      source  = "spacelift-io/spacelift"
      version = "~> 1.0"
    }
  }

  # No backend block - uses local state for bootstrap
}

provider "spacelift" {
  # API key ID and secret are expected to be set via environment variables:
  # SPACELIFT_API_KEY_ID
  # SPACELIFT_API_KEY_SECRET
  # Or you can set them via variables (not recommended for security)
}

# Data source to get the space ID
data "spacelift_space" "dataeng" {
  name = "DataEng"
}

# Create the Spacelift stack for the hermes repository
resource "spacelift_stack" "hermes" {
  name        = var.stack_name
  space_id    = data.spacelift_space.dataeng.id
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

  name = "${var.stack_name}-aws-integration"

  # Role ARN that Spacelift will assume
  role_arn                       = var.aws_role_arn
  generate_credentials_in_worker = true

  # Attach to the stack
  space_id = data.spacelift_space.dataeng.id
}

# Attach the AWS integration to the stack
resource "spacelift_aws_integration_attachment" "hermes" {
  count = var.create_aws_integration ? 1 : 0

  integration_id = spacelift_aws_integration.hermes[0].id
  stack_id       = spacelift_stack.hermes.id
  read           = true
  write          = true
}

# ==============================================================================
# SPACELIFT STACK MODULE
# ==============================================================================
# Creates a Spacelift stack with optional AWS integration and environment variables.
#
# Usage:
#   module "my_stack" {
#     source = "../../../modules/spacelift/stack"
#
#     name         = "hermes-my-stack"
#     description  = "My stack description"
#     space_id     = "hermes-01K70EXQZMX84E859QSVVS2TFW"
#     repository   = "hermes"
#     branch       = "main"
#     project_root = "terraform/my-stack"
#
#     aws_integration = {
#       enabled  = true
#       role_arn = "arn:aws:iam::123456789012:role/spacelift-role"
#     }
#   }

terraform {
  required_providers {
    spacelift = {
      source  = "spacelift-io/spacelift"
      version = ">= 1.0"
    }
  }
}

# ==============================================================================
# SPACELIFT STACK
# ==============================================================================

resource "spacelift_stack" "this" {
  name        = var.name
  space_id    = var.space_id
  description = var.description

  # VCS settings
  repository   = var.repository
  branch       = var.branch
  project_root = var.project_root

  # Track changes to shared modules
  additional_project_globs = var.additional_project_globs

  # Deployment settings
  autodeploy = var.autodeploy

  # Terraform/OpenTofu settings
  terraform_version       = var.terraform_version
  terraform_workflow_tool = var.terraform_workflow_tool

  # Worker pool (optional)
  worker_pool_id = var.worker_pool_id

  # State management
  manage_state = var.manage_state

  # Labels for organization
  labels = var.labels
}

# ==============================================================================
# AWS INTEGRATION
# ==============================================================================

resource "spacelift_aws_integration" "this" {
  count = var.aws_integration.enabled ? 1 : 0

  name             = "${var.name}-aws-integration"
  space_id         = var.space_id
  role_arn         = var.aws_integration.role_arn
  duration_seconds = var.aws_integration.duration_seconds
}

resource "spacelift_aws_integration_attachment" "this" {
  count = var.aws_integration.enabled ? 1 : 0

  integration_id = spacelift_aws_integration.this[0].id
  stack_id       = spacelift_stack.this.id
  read           = true
  write          = true
}

# ==============================================================================
# ENVIRONMENT VARIABLES
# ==============================================================================

resource "spacelift_environment_variable" "this" {
  for_each = var.environment_variables

  stack_id   = spacelift_stack.this.id
  name       = each.key
  value      = each.value.value
  write_only = lookup(each.value, "sensitive", false)
}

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
    key    = "spacelift/data-sandbox/throwaway-test/terraform.tfstate"
    region = "us-east-1"
  }
}

provider "spacelift" {
  api_key_endpoint = "https://crisistextline.app.spacelift.io"
}

module "stack" {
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
  manage_state      = var.manage_state
  labels            = var.labels

  aws_integration = {
    enabled  = var.create_aws_integration
    role_arn = var.aws_role_arn
  }
}

# ==============================================================================
# CTL-DEV GITHUB ACTIONS SERVICE PRINCIPAL
# ==============================================================================
# Creates a Databricks Service Principal with OBO token for GitHub Actions
# in the ctl-dev workspace

terraform {
  required_version = ">= 1.5"

  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.0"
    }
  }

  backend "s3" {
    bucket         = "hermes-ctl-databricks-terraform-state"
    key            = "bootstrap/ctl-dev-github-actions/service-principal/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "hermes-ctl-databricks-terraform-locks"
  }
}

# Databricks Provider Configuration
# Credentials are automatically read from AWS Secrets Manager (secrets.tf)
provider "databricks" {
  host  = local.databricks_host
  token = local.databricks_token
}

# Data sources
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Local variables
locals {
  account_id   = data.aws_caller_identity.current.account_id
  region       = data.aws_region.current.name
  workspace_id = var.workspace_id
  
  name_prefix = "${var.workspace_id}-${local.region}-github-actions"

  common_tags = merge(var.common_tags, {
    Environment = var.workspace_id
    Workspace   = var.workspace_id
    Project     = var.project_name
    ManagedBy   = "terraform"
    Module      = "github-actions-service-principal"
    Purpose     = "github-actions-deployment"
  })
}

# ==============================================================================
# DATABRICKS SERVICE PRINCIPAL
# ==============================================================================

module "github_actions_service_principal" {
  source = "../../../modules/databricks-service-principal"

  display_name               = local.name_prefix
  add_to_pat_group           = true
  create_obo_token           = true
  obo_token_comment          = "GitHub Actions deployment token for ${var.workspace_id}"
  obo_token_lifetime_seconds = 0 # No expiration
}

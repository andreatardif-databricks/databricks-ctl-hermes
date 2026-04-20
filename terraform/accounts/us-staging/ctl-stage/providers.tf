# terraform/accounts/us-staging/ctl-stage/providers.tf
# Provider configuration for ctl-stage Databricks workspace

terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.50"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.11"
    }
  }
}

# ==============================================================================
# AWS PROVIDER - us-staging account
# ==============================================================================
# Primary provider for creating resources in us-staging account
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = var.common_tags
  }
}

# ==============================================================================
# AWS PROVIDER - ctl-databricks account (for reading secrets)
# ==============================================================================
# Used to read Databricks account credentials from Secrets Manager.
#
# ARCHITECTURAL DECISION: Credentials are centralized in ctl-databricks account
# ----------------------------------------------------------------------------------
# All Databricks-related credentials are stored in ctl-databricks Secrets Manager:
# - Account-level credentials (service principal with account admin permissions)
# - Workspace-level tokens (e.g., databricks/workspace-tf-tokens/ctl-dev-us-east-1)
#
# Reasons for centralization:
# 1. Unity Catalog metastore is in ctl-databricks account
# 2. Consistent location for all Databricks secrets across workspaces
# 3. Single place to manage Databricks account-level access
# 4. Existing Spacelift integrations already have ctl-databricks access
#
# The Databricks control plane itself is hosted by Databricks (accounts.cloud.databricks.com),
# not in any of our AWS accounts.
provider "aws" {
  alias  = "ctl_databricks"
  region = var.aws_region

  assume_role {
    role_arn = var.ctl_databricks_secrets_role_arn
  }
}

# ==============================================================================
# DATABRICKS PROVIDER - Account Level (MWS API)
# ==============================================================================
# For creating workspaces, credentials, storage configs, and network configs
# Uses service principal OAuth authentication
provider "databricks" {
  alias      = "mws"
  host       = "https://accounts.cloud.databricks.com"
  account_id = var.databricks_account_id

  # OAuth machine-to-machine authentication using service principal
  # Credentials read from Secrets Manager in ctl-databricks account
  client_id     = local.databricks_account_client_id
  client_secret = local.databricks_account_client_secret
}

# ==============================================================================
# DATABRICKS PROVIDER - Workspace Level
# ==============================================================================
# For configuring the workspace after creation (users, groups, etc.)
# This provider is configured dynamically after workspace creation
provider "databricks" {
  alias = "workspace"
  host  = local.workspace_host

  # Use OAuth M2M authentication via the account-level service principal.
  # This decouples the workspace provider from any PAT token, allowing
  # databricks_token.workspace_automation to be rotated independently.
  client_id     = local.databricks_account_client_id
  client_secret = local.databricks_account_client_secret
}

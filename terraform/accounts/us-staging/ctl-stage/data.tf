# terraform/accounts/us-staging/ctl-stage/data.tf
# Data sources for ctl-stage Databricks workspace

# ==============================================================================
# AWS DATA SOURCES
# ==============================================================================

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

# ==============================================================================
# SHARED INFRASTRUCTURE STATE
# ==============================================================================
# Read VPC configuration from the shared-infrastructure stack
data "terraform_remote_state" "shared_infrastructure" {
  backend = "s3"
  config = {
    bucket = "hermes-us-staging-terraform-state"
    key    = "accounts/us-staging/shared-infrastructure/terraform.tfstate"
    region = "us-east-1"
  }
}

# ==============================================================================
# DATABRICKS ACCOUNT CREDENTIALS
# ==============================================================================
# Read Databricks account-level service principal credentials from Secrets Manager
# These credentials are stored in the ctl-databricks account
data "aws_secretsmanager_secret" "databricks_account_credentials" {
  provider = aws.ctl_databricks
  name     = var.databricks_account_credentials_secret
}

data "aws_secretsmanager_secret_version" "databricks_account_credentials" {
  provider  = aws.ctl_databricks
  secret_id = data.aws_secretsmanager_secret.databricks_account_credentials.id
}

# ==============================================================================
# DATABRICKS DATA SOURCES
# ==============================================================================

# Get the Databricks cross-account policy for IAM role
data "databricks_aws_assume_role_policy" "this" {
  provider    = databricks.mws
  external_id = var.databricks_account_id
}

data "databricks_aws_crossaccount_policy" "this" {
  provider = databricks.mws
}

# Get available zones for the region
data "aws_availability_zones" "available" {
  state = "available"
}

# ==============================================================================
# LOCALS
# ==============================================================================

locals {
  # Parse Databricks account credentials from Secrets Manager
  # Secret format (from wakanda-data-pipeline): databricks_client_id, databricks_client_secret, databricks_account_id
  databricks_account_credentials   = jsondecode(data.aws_secretsmanager_secret_version.databricks_account_credentials.secret_string)
  databricks_account_client_id     = local.databricks_account_credentials.databricks_client_id
  databricks_account_client_secret = local.databricks_account_credentials.databricks_client_secret

  # VPC configuration from shared infrastructure
  vpc_id             = data.terraform_remote_state.shared_infrastructure.outputs.vpc_id
  private_subnet_ids = data.terraform_remote_state.shared_infrastructure.outputs.private_subnet_ids
  vpc_cidr_block     = data.terraform_remote_state.shared_infrastructure.outputs.vpc_cidr_block

  # Workspace configuration (populated after workspace creation)
  workspace_host  = try(databricks_mws_workspaces.this.workspace_url, "")
  workspace_token = try(databricks_mws_workspaces.this.token[0].token_value, "")

  # Resource naming -- workspace_name already includes the region
  resource_prefix = var.workspace_name
}

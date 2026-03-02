# terraform/accounts/us-staging/ctl-stage/databricks.tf
# Databricks MWS workspace configuration

# ==============================================================================
# MWS CREDENTIALS
# ==============================================================================
# Register the cross-account IAM role with Databricks

resource "databricks_mws_credentials" "this" {
  provider         = databricks.mws
  account_id       = var.databricks_account_id
  role_arn         = aws_iam_role.databricks_cross_account.arn
  credentials_name = "${local.resource_prefix}-credentials"

  depends_on = [aws_iam_role_policy.databricks_cross_account]
}

# ==============================================================================
# MWS STORAGE CONFIGURATION
# ==============================================================================
# Register the S3 bucket for workspace root storage

resource "databricks_mws_storage_configurations" "this" {
  provider                   = databricks.mws
  account_id                 = var.databricks_account_id
  bucket_name                = aws_s3_bucket.workspace_root.id
  storage_configuration_name = "${local.resource_prefix}-storage"

  depends_on = [aws_s3_bucket_policy.workspace_root]
}

# ==============================================================================
# MWS NETWORK CONFIGURATION
# ==============================================================================
# Register the VPC and subnets for workspace networking

resource "databricks_mws_networks" "this" {
  provider           = databricks.mws
  account_id         = var.databricks_account_id
  network_name       = "${local.resource_prefix}-network"
  vpc_id             = local.vpc_id
  subnet_ids         = local.private_subnet_ids
  security_group_ids = [aws_security_group.databricks.id]
}

# ==============================================================================
# MWS WORKSPACE
# ==============================================================================
# Create the Databricks workspace

resource "databricks_mws_workspaces" "this" {
  provider       = databricks.mws
  account_id     = var.databricks_account_id
  aws_region     = var.aws_region
  workspace_name = "${var.workspace_name}-${var.aws_region}"

  credentials_id           = databricks_mws_credentials.this.credentials_id
  storage_configuration_id = databricks_mws_storage_configurations.this.storage_configuration_id
  network_id               = databricks_mws_networks.this.network_id

  # Create a provisioning token for initial workspace configuration
  token {
    comment          = "Terraform provisioning token"
    lifetime_seconds = 86400 * 60 # 60 days
  }
}

# ==============================================================================
# METASTORE ASSIGNMENT
# ==============================================================================
# Assign the existing Unity Catalog metastore to this workspace
# The metastore is in the ctl-databricks account

resource "databricks_metastore_assignment" "this" {
  provider     = databricks.mws
  workspace_id = databricks_mws_workspaces.this.workspace_id
  metastore_id = var.metastore_id
}

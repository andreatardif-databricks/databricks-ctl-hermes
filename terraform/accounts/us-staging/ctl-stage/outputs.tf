# terraform/accounts/us-staging/ctl-stage/outputs.tf
# Outputs for ctl-stage Databricks workspace

# ==============================================================================
# WORKSPACE OUTPUTS
# ==============================================================================

output "workspace_id" {
  description = "Databricks workspace ID"
  value       = databricks_mws_workspaces.this.workspace_id
}

output "workspace_url" {
  description = "Databricks workspace URL"
  value       = databricks_mws_workspaces.this.workspace_url
}

output "workspace_name" {
  description = "Databricks workspace name"
  value       = var.workspace_name
}

# ==============================================================================
# AWS RESOURCE OUTPUTS
# ==============================================================================

output "workspace_root_bucket_name" {
  description = "S3 bucket name for workspace root storage"
  value       = aws_s3_bucket.workspace_root.id
}

output "workspace_root_bucket_arn" {
  description = "S3 bucket ARN for workspace root storage"
  value       = aws_s3_bucket.workspace_root.arn
}

output "databricks_cross_account_role_arn" {
  description = "IAM role ARN for Databricks cross-account access"
  value       = aws_iam_role.databricks_cross_account.arn
}

output "unity_catalog_access_role_arn" {
  description = "IAM role ARN for Unity Catalog S3 access"
  value       = aws_iam_role.unity_catalog_access.arn
}

output "databricks_security_group_id" {
  description = "Security group ID for Databricks clusters"
  value       = aws_security_group.databricks.id
}

# ==============================================================================
# DATABRICKS MWS RESOURCE IDS
# ==============================================================================

output "credentials_id" {
  description = "Databricks MWS credentials ID"
  value       = databricks_mws_credentials.this.credentials_id
}

output "storage_configuration_id" {
  description = "Databricks MWS storage configuration ID"
  value       = databricks_mws_storage_configurations.this.storage_configuration_id
}

output "network_id" {
  description = "Databricks MWS network ID"
  value       = databricks_mws_networks.this.network_id
}

# ==============================================================================
# NETWORKING OUTPUTS (from shared infrastructure)
# ==============================================================================

output "vpc_id" {
  description = "VPC ID used by the workspace"
  value       = local.vpc_id
}

output "private_subnet_ids" {
  description = "Private subnet IDs used by the workspace"
  value       = local.private_subnet_ids
}

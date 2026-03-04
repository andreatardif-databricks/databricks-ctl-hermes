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

# ==============================================================================
# WORKSPACE DEPENDENCIES (for user-base module)
# ==============================================================================

output "workspace_automation_token_secret_arn" {
  description = "ARN of the secret containing workspace automation token"
  value       = module.workspace_automation_token.secret_arn
}

output "workspace_library_bucket_name" {
  description = "Name of the workspace library bucket"
  value       = module.workspace_library_bucket.bucket_name
}

output "workspace_library_bucket_arn" {
  description = "ARN of the workspace library bucket"
  value       = module.workspace_library_bucket.bucket_arn
}

output "workspace_library_bucket_access_policy_arn" {
  description = "ARN of the IAM policy for library bucket access"
  value       = module.workspace_library_bucket_policy.arn
}

output "databricks_cross_account_role_name" {
  description = "Name of the Databricks cross-account IAM role"
  value       = aws_iam_role.databricks_cross_account.name
}

# ==============================================================================
# SERVICE PRINCIPAL OUTPUTS
# ==============================================================================

output "github_actions_sp_application_id" {
  description = "Application ID of the GitHub Actions Databricks service principal"
  value       = module.github_actions_service_principal.application_id
}

output "github_actions_sp_display_name" {
  description = "Display name of the GitHub Actions Databricks service principal"
  value       = module.github_actions_service_principal.display_name
}

output "chimera_sp_application_id" {
  description = "Application ID of the chimera run-as Databricks service principal"
  value       = module.run_as_service_principals["chimera"].application_id
}

output "chimera_sp_display_name" {
  description = "Display name of the chimera run-as Databricks service principal"
  value       = module.run_as_service_principals["chimera"].display_name
}

output "databricks_credentials_secret_name" {
  description = "Name of the Secrets Manager secret containing GitHub Actions Databricks credentials"
  value       = module.databricks_credentials_secret.secret_name
}

output "databricks_credentials_secret_arn" {
  description = "ARN of the Secrets Manager secret containing GitHub Actions Databricks credentials"
  value       = module.databricks_credentials_secret.secret_arn
}

# ==============================================================================
# UNITY CATALOG OUTPUTS
# ==============================================================================

output "catalogs_created" {
  description = "Map of catalogs created (ctl_stage_bronze, ctl_stage_silver)"
  value       = module.catalog_creation_and_permissions.catalogs_created
}

output "catalog_grants_applied" {
  description = "List of catalogs that have grants applied"
  value       = module.catalog_creation_and_permissions.catalog_grants_applied
}

output "catalog_names" {
  description = "Map of catalog keys to full catalog names"
  value       = module.catalog_creation_and_permissions.catalog_names
}

output "storage_credential_name" {
  description = "Name of the storage credential for preprod redpanda cross-account access"
  value       = module.redpanda_stage_storage_credential.name
}

output "storage_credential_id" {
  description = "ID of the storage credential for preprod redpanda cross-account access"
  value       = module.redpanda_stage_storage_credential.id
}

output "external_location_name" {
  description = "Name of the external location for preprod ctl-stage redpanda bucket"
  value       = module.redpanda_stage_external_location.name
}

output "external_location_url" {
  description = "URL of the external location"
  value       = module.redpanda_stage_external_location.url
}

output "external_location_id" {
  description = "ID of the external location"
  value       = module.redpanda_stage_external_location.id
}

# terraform/accounts/ctl-databricks/ctl-datascience/outputs.tf

# ==============================================================================
# RESEARCH & IMPACT BACKUP OUTPUTS
# ==============================================================================

output "bucket_name" {
  description = "The name of the Research & Impact backup S3 bucket"
  value       = module.research_impact_backup_s3_bucket.bucket_name
}

output "bucket_arn" {
  description = "The ARN of the Research & Impact backup S3 bucket"
  value       = module.research_impact_backup_s3_bucket.bucket_arn
}

output "bucket_id" {
  description = "The ID of the Research & Impact backup S3 bucket"
  value       = module.research_impact_backup_s3_bucket.bucket_id
}

output "instance_profile_role_name" {
  description = "The name of the IAM role associated with the Databricks instance profile"
  value       = local.instance_profile_role_name
}

output "iam_policy_arn" {
  description = "The ARN of the IAM policy for backup bucket access"
  value       = module.research_impact_backup_access_policy.arn
}

output "iam_policy_id" {
  description = "The ID of the IAM policy for backup bucket access"
  value       = module.research_impact_backup_access_policy.id
}

# ==============================================================================
# SERVING ENDPOINT API ACCESS OUTPUTS
# ==============================================================================

output "serving_endpoint_service_principals" {
  description = "Map of service principal names to their details"
  value = {
    for name, sp in module.serving_endpoint_service_principals : name => {
      application_id       = sp.application_id
      service_principal_id = sp.service_principal_id
      display_name         = sp.display_name
      secret_path          = "/databricks/${var.workspace_name}/${name}/token"
      endpoints            = var.serving_endpoint_access[name].endpoints
    }
  }
}

output "serving_endpoint_secret_arns" {
  description = "Map of service principal names to their secret ARNs"
  value       = { for name, secret in module.serving_endpoint_token_secrets : name => secret.secret_arn }
}

# DATA-2085: ARN of the api-router OAuth M2M credentials secret in this
# (ctl-databricks) AWS account. Exposed so operators can find it when
# manually copying the JSON payload into the preprod AWS account.
output "api_router_oauth_credentials_secret_arn" {
  description = "ARN of the api-router OAuth M2M credentials secret (source of manual copy to preprod)"
  value       = module.api_router_oauth_m2m_secret.secret_arn
}

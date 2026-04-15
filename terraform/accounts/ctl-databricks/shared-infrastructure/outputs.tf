# terraform/accounts/ctl-databricks/shared-infrastructure/outputs.tf

output "bucket_id" {
  description = "The name of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_id
}

output "bucket_arn" {
  description = "The ARN of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_arn
}

output "bucket_name" {
  description = "The name of the Redpanda ingestion S3 bucket"
  value       = module.redpanda_ingest_bucket.bucket_name
}

output "bucket_region" {
  description = "The AWS region where the bucket is located"
  value       = module.redpanda_ingest_bucket.bucket_region
}

# ==============================================================================
# UNITY CATALOG STORAGE CREDENTIAL OUTPUTS
# ==============================================================================

output "uc_storage_credential_redpanda_role_arn" {
  description = "ARN of the Unity Catalog storage credential role for redpanda"
  value       = module.uc_storage_credential_redpanda.role_arn

  # This will be: arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda
}

output "uc_storage_credential_redpanda_role_name" {
  description = "Name of the Unity Catalog storage credential role for redpanda"
  value       = module.uc_storage_credential_redpanda.role
}

output "uc_storage_credential_redpanda_preprod_role_arn" {
  description = "ARN of the Unity Catalog storage credential role for preprod redpanda bucket"
  value       = module.uc_storage_credential_redpanda_preprod.role_arn
  # This will be: arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda-preprod
}

output "uc_storage_credential_redpanda_preprod_role_name" {
  description = "Name of the Unity Catalog storage credential role for preprod redpanda bucket"
  value       = module.uc_storage_credential_redpanda_preprod.role
}

output "uc_storage_credential_redpanda_prod_role_arn" {
  description = "ARN of the Unity Catalog storage credential role for prod redpanda bucket"
  value       = module.uc_storage_credential_redpanda_prod.role_arn
  # This will be: arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda-prod
}

output "uc_storage_credential_redpanda_prod_role_name" {
  description = "Name of the Unity Catalog storage credential role for prod redpanda bucket"
  value       = module.uc_storage_credential_redpanda_prod.role
}

output "uc_storage_credential_platformdb_stage_role_arn" {
  description = "ARN of the Unity Catalog storage credential role for us-stage-platformdb-ingest-raw bucket"
  value       = module.uc_storage_credential_platformdb_stage.role_arn
  # This will be: arn:aws:iam::135624721198:role/databricks-uc-storage-credential-platformdb-stage
}

output "uc_storage_credential_platformdb_stage_role_name" {
  description = "Name of the Unity Catalog storage credential role for platformdb-stage bucket"
  value       = module.uc_storage_credential_platformdb_stage.role
}

# ==============================================================================
# UNITY CATALOG SERVICE CREDENTIAL OUTPUTS
# ==============================================================================

# ==============================================================================
# CHIMERA KMS SERVICE CREDENTIAL OUTPUTS
# ==============================================================================

output "uc_service_credential_chimera_kms_role_arn" {
  description = "ARN of the Unity Catalog service credential role for Chimera KMS decrypt access"
  value       = module.uc_service_credential_chimera_kms.role_arn

  # This will be: arn:aws:iam::135624721198:role/{project}-{environment}-service-credentials-chimera-kms
}

output "uc_service_credential_chimera_kms_role_name" {
  description = "Name of the Unity Catalog service credential role for Chimera KMS"
  value       = module.uc_service_credential_chimera_kms.role
}

output "uc_service_credential_secrets_role_arn" {
  description = "ARN of the Unity Catalog service credential role for Secrets Manager access"
  value       = module.uc_service_credential_secrets.role_arn

  # This will be: arn:aws:iam::135624721198:role/{project}-{environment}-service-credentials-secrets
}

output "uc_service_credential_secrets_role_name" {
  description = "Name of the Unity Catalog service credential role for Secrets Manager"
  value       = module.uc_service_credential_secrets.role
}

output "uc_service_credential_secrets_prod_role_arn" {
  description = "ARN of the Unity Catalog service credential role for ctl-prod Secrets Manager access"
  value       = module.uc_service_credential_secrets_prod.role_arn

  # This will be: arn:aws:iam::135624721198:role/hermes-ctl-prod-service-credentials-secrets
}

output "uc_service_credential_secrets_prod_role_name" {
  description = "Name of the Unity Catalog service credential role for ctl-prod Secrets Manager"
  value       = module.uc_service_credential_secrets_prod.role
}

# ==============================================================================
# PRIVATE AI OUTPUTS
# ==============================================================================

output "private_ai_acm_certificate_arn" {
  description = "ARN of the validated ACM certificate for private-ai.private.ctl-dev.ctlinternal.org"
  value       = module.private_ai_cert.validated_certificate_arn
}

output "private_ai_nlb_dns_name" {
  description = "DNS name of the Private AI NLB (use for validation before Route53 cutover)"
  value       = module.private_ai_nlb.lb_dns_name
}

output "private_ai_instance_ips" {
  description = "Map of AZ → private IP for each Private AI EC2 instance"
  value       = { for az, instance in module.private_ai : az => instance.instance_private_ip }
}

output "private_ai_security_group_ids" {
  description = "Map of AZ → security group ID for each Private AI EC2 instance"
  value       = { for az, instance in module.private_ai : az => instance.security_group_id }
}

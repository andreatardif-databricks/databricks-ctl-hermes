# ==============================================================================
# REDPANDA OUTPUTS
# ==============================================================================

# ------------------------------------------------------------------------------
# AWS CREDENTIALS FOR REDPANDA SECRETS STORE
# ------------------------------------------------------------------------------
# These secrets are automatically created in Redpanda's Secrets Store by Terraform
# No manual action required!

output "redpanda_secret_aws_access_key_id" {
  description = "Redpanda secret name for AWS Access Key ID (auto-created)"
  value       = redpanda_secret.aws_access_key_id.name
}

output "redpanda_secret_aws_secret_access_key" {
  description = "Redpanda secret name for AWS Secret Access Key (auto-created)"
  value       = redpanda_secret.aws_secret_access_key.name
}

output "redpanda_aws_access_key_id" {
  description = "AWS Access Key ID value (for reference)"
  value       = module.redpanda_s3_pipeline_user.access_key_id
  sensitive   = true
}

output "redpanda_aws_secret_access_key" {
  description = "AWS Secret Access Key value (for reference)"
  value       = module.redpanda_s3_pipeline_user.secret_access_key
  sensitive   = true
}

output "redpanda_aws_credentials_secret_arn" {
  description = "AWS Secrets Manager ARN containing backup of credentials"
  value       = module.redpanda_s3_pipeline_user.access_key_id_secret_arn
}

output "redpanda_iam_user_name" {
  description = "IAM user name for Redpanda pipeline"
  value       = module.redpanda_s3_pipeline_user.user_name
}

# ------------------------------------------------------------------------------
# RESOURCE GROUP
# ------------------------------------------------------------------------------

output "redpanda_resource_group_id" {
  description = "Redpanda resource group ID"
  value       = module.redpanda_resource_group.id
}

output "redpanda_resource_group_name" {
  description = "Redpanda resource group name"
  value       = module.redpanda_resource_group.name
}

# ------------------------------------------------------------------------------
# NETWORK
# ------------------------------------------------------------------------------

output "redpanda_network_id" {
  description = "Redpanda network ID"
  value       = module.redpanda_network.id
}

output "redpanda_network_name" {
  description = "Redpanda network name"
  value       = module.redpanda_network.name
}

# ------------------------------------------------------------------------------
# CLUSTER
# ------------------------------------------------------------------------------

output "redpanda_cluster_id" {
  description = "Redpanda cluster ID"
  value       = module.redpanda_cluster.id
}

output "redpanda_cluster_name" {
  description = "Redpanda cluster name"
  value       = module.redpanda_cluster.name
}

output "redpanda_cluster_api_url" {
  description = "Redpanda cluster API URL"
  value       = module.redpanda_cluster.cluster_api_url
  sensitive   = true
}

output "redpanda_kafka_brokers" {
  description = "Kafka broker endpoint list"
  value       = module.redpanda_cluster.kafka_api.seed_brokers
}

# ------------------------------------------------------------------------------
# PIPELINE
# ------------------------------------------------------------------------------

output "redpanda_pipeline_id" {
  description = "Pipeline ID"
  value       = module.redpanda_postgres_to_s3_pipeline.id
}

output "redpanda_pipeline_name" {
  description = "Pipeline display name"
  value       = module.redpanda_postgres_to_s3_pipeline.display_name
}

output "redpanda_pipeline_state" {
  description = "Pipeline current state"
  value       = module.redpanda_postgres_to_s3_pipeline.state
}

output "redpanda_pipeline_url" {
  description = "Pipeline HTTP server URL (if applicable)"
  value       = module.redpanda_postgres_to_s3_pipeline.url
}

# ------------------------------------------------------------------------------
# IAM (moved to section below with full S3 access info)
# ------------------------------------------------------------------------------

# ------------------------------------------------------------------------------
# CONNECTION INFO
# ------------------------------------------------------------------------------

output "redpanda_connection_info" {
  description = "Redpanda connection information (for service integration)"
  value = {
    cluster_id     = module.redpanda_cluster.id
    cluster_name   = module.redpanda_cluster.name
    kafka_brokers  = module.redpanda_cluster.kafka_api.seed_brokers
    pipeline_id    = module.redpanda_postgres_to_s3_pipeline.id
    pipeline_name  = module.redpanda_postgres_to_s3_pipeline.display_name
    pipeline_state = module.redpanda_postgres_to_s3_pipeline.state
    s3_bucket      = var.redpanda_s3_bucket
    s3_path_prefix = var.redpanda_s3_path_prefix
  }
  sensitive = true
}

# ------------------------------------------------------------------------------
# IAM ROLE FOR S3 ACCESS
# ------------------------------------------------------------------------------

output "redpanda_s3_access_role_arn" {
  description = "ARN of the IAM role that Redpanda pipeline assumes for S3 access"
  value       = module.redpanda_s3_access_role.role_arn
}

output "redpanda_s3_access_role_name" {
  description = "Name of the IAM role for Redpanda S3 access"
  value       = module.redpanda_s3_access_role.role
}

output "redpanda_s3_access_policy_arn" {
  description = "ARN of the IAM policy attached to Redpanda S3 access role"
  value       = module.redpanda_s3_access_policy.arn
}

output "redpanda_s3_access_info" {
  description = "Information about Redpanda S3 access configuration"
  value       = <<-EOT
    
    ========================================
    REDPANDA S3 ACCESS - AUTOMATIC CONFIGURATION
    ========================================
    
    ✅ IAM Role Created: ${module.redpanda_s3_access_role.role}
    ✅ Role ARN: ${module.redpanda_s3_access_role.role_arn}
    ✅ S3 Policy Attached: ${module.redpanda_s3_access_policy.name}
    
    The Redpanda pipeline is configured to assume this role automatically.
    No manual steps required!
    
    Trust Policy:
    - Allows Redpanda-managed roles (redpanda-*) to assume this role
    - Allows EC2 service principal (for BYOC compute)
    
    S3 Permissions:
    - Bucket: ${var.redpanda_s3_bucket}
    - Path Prefix: ${var.redpanda_s3_path_prefix}
    - Actions: List, Get, Put, Delete
    
    Verification:
    -------------
    aws iam get-role --profile preprod-sso-developer \\
      --role-name ${module.redpanda_s3_access_role.role}
    
    aws iam list-attached-role-policies --profile preprod-sso-developer \\
      --role-name ${module.redpanda_s3_access_role.role}
    
    ========================================
  EOT
}

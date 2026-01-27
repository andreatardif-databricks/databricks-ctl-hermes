# ==============================================================================
# REDPANDA OUTPUTS
# ==============================================================================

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
# IAM
# ------------------------------------------------------------------------------

output "redpanda_s3_access_role_arn" {
  description = "Redpanda S3 access IAM Role ARN"
  value       = var.redpanda_s3_use_iam_role ? aws_iam_role.redpanda_s3_access[0].arn : null
}

# ------------------------------------------------------------------------------
# SECRETS
# ------------------------------------------------------------------------------

output "redpanda_secrets_arn" {
  description = "Redpanda credentials Secrets Manager ARN"
  value       = var.store_redpanda_secrets ? aws_secretsmanager_secret.redpanda_credentials[0].arn : null
}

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

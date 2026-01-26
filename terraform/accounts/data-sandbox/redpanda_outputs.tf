# ==============================================================================
# REDPANDA OUTPUTS
# ==============================================================================

# ------------------------------------------------------------------------------
# RESOURCE GROUP
# ------------------------------------------------------------------------------

output "redpanda_resource_group_id" {
  description = "Redpanda 資源群組 ID"
  value       = module.redpanda_resource_group.id
}

output "redpanda_resource_group_name" {
  description = "Redpanda 資源群組名稱"
  value       = module.redpanda_resource_group.name
}

# ------------------------------------------------------------------------------
# NETWORK
# ------------------------------------------------------------------------------

output "redpanda_network_id" {
  description = "Redpanda 網路 ID"
  value       = module.redpanda_network.id
}

output "redpanda_network_name" {
  description = "Redpanda 網路名稱"
  value       = module.redpanda_network.name
}

# ------------------------------------------------------------------------------
# CLUSTER
# ------------------------------------------------------------------------------

output "redpanda_cluster_id" {
  description = "Redpanda 叢集 ID"
  value       = module.redpanda_cluster.id
}

output "redpanda_cluster_name" {
  description = "Redpanda 叢集名稱"
  value       = module.redpanda_cluster.name
}

output "redpanda_cluster_api_url" {
  description = "Redpanda 叢集 API URL"
  value       = module.redpanda_cluster.cluster_api_url
  sensitive   = true
}

output "redpanda_kafka_brokers" {
  description = "Kafka 代理程式端點清單"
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
  description = "Pipeline 顯示名稱"
  value       = module.redpanda_postgres_to_s3_pipeline.display_name
}

output "redpanda_pipeline_state" {
  description = "Pipeline 當前狀態"
  value       = module.redpanda_postgres_to_s3_pipeline.state
}

output "redpanda_pipeline_url" {
  description = "Pipeline HTTP 伺服器 URL（如適用）"
  value       = module.redpanda_postgres_to_s3_pipeline.url
}

# ------------------------------------------------------------------------------
# IAM
# ------------------------------------------------------------------------------

output "redpanda_s3_access_role_arn" {
  description = "Redpanda S3 存取 IAM Role ARN"
  value       = var.redpanda_s3_use_iam_role ? aws_iam_role.redpanda_s3_access[0].arn : null
}

# ------------------------------------------------------------------------------
# SECRETS
# ------------------------------------------------------------------------------

output "redpanda_secrets_arn" {
  description = "Redpanda 憑證 Secrets Manager ARN"
  value       = var.store_redpanda_secrets ? aws_secretsmanager_secret.redpanda_credentials[0].arn : null
}

# ------------------------------------------------------------------------------
# CONNECTION INFO（整合資訊）
# ------------------------------------------------------------------------------

output "redpanda_connection_info" {
  description = "Redpanda 連線資訊（用於其他服務整合）"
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

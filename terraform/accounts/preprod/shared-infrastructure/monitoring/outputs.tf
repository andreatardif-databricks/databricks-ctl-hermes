# terraform/accounts/preprod/shared-infrastructure/monitoring/outputs.tf

output "datadog_agent_cluster_arn" {
  description = "ECS cluster ARN for the Datadog Agent"
  value       = module.datadog_agent.cluster_arn
}

output "datadog_agent_ecr_repository_url" {
  description = "ECR repository URL for the custom Datadog Agent image"
  value       = module.datadog_agent_ecr.repository_url
}

output "redpanda_prometheus_secret_arn" {
  description = "Secrets Manager ARN for Redpanda Prometheus credentials"
  value       = module.redpanda_prometheus_secret.secret_arn
}

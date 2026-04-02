# terraform/accounts/prod/shared-infrastructure/monitoring/outputs.tf

output "datadog_agent_cluster_arn" {
  description = "ECS cluster ARN for the Datadog Agent"
  value       = module.datadog_agent.cluster_arn
}

output "redpanda_prometheus_secret_arn" {
  description = "Secrets Manager ARN for Redpanda Prometheus credentials"
  value       = module.redpanda_prometheus_secret.secret_arn
}

output "id" {
  description = "The ID of the serverless cluster"
  value       = redpanda_serverless_cluster.this.id
}

output "name" {
  description = "Name of the serverless cluster"
  value       = redpanda_serverless_cluster.this.name
}

output "cluster_api_url" {
  description = "The URL of the dataplane API for the serverless cluster"
  value       = redpanda_serverless_cluster.this.cluster_api_url
}

output "resource_group_id" {
  description = "The ID of the Resource Group"
  value       = redpanda_serverless_cluster.this.resource_group_id
}

output "serverless_region" {
  description = "Redpanda specific region of the serverless cluster"
  value       = redpanda_serverless_cluster.this.serverless_region
}

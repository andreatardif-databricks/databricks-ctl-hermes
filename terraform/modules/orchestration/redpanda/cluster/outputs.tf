output "id" {
  description = "ID of the cluster"
  value       = redpanda_cluster.this.id
}

output "name" {
  description = "Name of the cluster"
  value       = redpanda_cluster.this.name
}

output "cluster_api_url" {
  description = "The URL of the cluster API"
  value       = redpanda_cluster.this.cluster_api_url
}

output "state" {
  description = "Current state of the cluster"
  value       = redpanda_cluster.this.state
}

output "created_at" {
  description = "Timestamp when the cluster was created"
  value       = redpanda_cluster.this.created_at
}

output "kafka_api" {
  description = "Cluster's Kafka API properties"
  value       = redpanda_cluster.this.kafka_api
}

output "schema_registry" {
  description = "Schema Registry properties"
  value       = redpanda_cluster.this.schema_registry
}

output "redpanda_console" {
  description = "Redpanda Console properties"
  value       = redpanda_cluster.this.redpanda_console
}

output "http_proxy" {
  description = "HTTP Proxy properties"
  value       = redpanda_cluster.this.http_proxy
}

output "prometheus" {
  description = "Prometheus metrics endpoint properties"
  value       = redpanda_cluster.this.prometheus
}

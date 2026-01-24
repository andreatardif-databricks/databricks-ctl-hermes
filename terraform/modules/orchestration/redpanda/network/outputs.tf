output "id" {
  description = "ID of the network"
  value       = redpanda_network.this.id
}

output "name" {
  description = "Name of the network"
  value       = redpanda_network.this.name
}

output "cloud_provider" {
  description = "Cloud provider of the network"
  value       = redpanda_network.this.cloud_provider
}

output "region" {
  description = "Region of the network"
  value       = redpanda_network.this.region
}

output "cluster_type" {
  description = "Cluster type associated with the network"
  value       = redpanda_network.this.cluster_type
}

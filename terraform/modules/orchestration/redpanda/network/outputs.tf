output "id" {
  description = "ID of the network"
  value       = var.cluster_type == "byoc" ? redpanda_network.byoc[0].id : redpanda_network.dedicated[0].id
}

output "name" {
  description = "Name of the network"
  value       = var.cluster_type == "byoc" ? redpanda_network.byoc[0].name : redpanda_network.dedicated[0].name
}

output "cloud_provider" {
  description = "Cloud provider of the network"
  value       = var.cluster_type == "byoc" ? redpanda_network.byoc[0].cloud_provider : redpanda_network.dedicated[0].cloud_provider
}

output "region" {
  description = "Region of the network"
  value       = var.cluster_type == "byoc" ? redpanda_network.byoc[0].region : redpanda_network.dedicated[0].region
}

output "cluster_type" {
  description = "Cluster type associated with the network"
  value       = var.cluster_type == "byoc" ? redpanda_network.byoc[0].cluster_type : redpanda_network.dedicated[0].cluster_type
}

# ==============================================================================
# REDPANDA SHARED INFRASTRUCTURE OUTPUTS
# ==============================================================================
# These outputs are consumed by dev/ and stage/ pipeline configurations

# ------------------------------------------------------------------------------
# RESOURCE GROUP
# ------------------------------------------------------------------------------

output "redpanda_resource_group_id" {
  description = "Redpanda resource group ID (for use by pipelines)"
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
  description = "Kafka broker endpoint list (for use by pipelines)"
  value       = module.redpanda_cluster.kafka_api.seed_brokers
}

# ------------------------------------------------------------------------------
# VPC PEERING
# ------------------------------------------------------------------------------

output "redpanda_to_us_staging_peering_id" {
  description = "VPC peering connection ID for Redpanda to us-staging Platform DB (cross-account, needs acceptance in TRM)"
  value       = module.redpanda_to_us_staging_platformdb_peering.vpc_peering_connection_id
}

output "redpanda_to_us_primary_peering_id" {
  description = "VPC peering connection ID for Redpanda to us-primary Platform DB (cross-account, needs acceptance in TRM)"
  value       = module.redpanda_to_us_primary_platformdb_peering.vpc_peering_connection_id
}

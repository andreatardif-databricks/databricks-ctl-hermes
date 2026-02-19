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

# ==============================================================================
# VPC
# ==============================================================================

output "redpanda_vpc_config" {
  description = "Redpanda VPC configuration information"
  value = {
    mode               = var.redpanda_use_existing_vpc ? "existing" : "new"
    vpc_id             = local.redpanda_vpc_id
    vpc_cidr           = local.redpanda_vpc_cidr
    private_subnet_ids = local.redpanda_private_subnet_ids
    route_table_ids    = local.redpanda_route_table_ids
    subnet_count       = length(local.redpanda_private_subnet_ids)
    route_table_count  = length(local.redpanda_route_table_ids)
  }
}

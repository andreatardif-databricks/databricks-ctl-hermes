/**
 * # Redpanda Cluster Module
 *
 * This module creates a Redpanda Cloud dedicated or BYOC cluster. Clusters are the core
 * computing resources that run Redpanda brokers.
 *
 * ## Usage
 *
 * ### Basic Dedicated Cluster (AWS)
 *
 * ```hcl
 * module "redpanda_cluster" {
 *   source = "../../modules/orchestration/redpanda/cluster"
 *
 *   name              = "production-cluster"
 *   resource_group_id = module.redpanda_rg.id
 *   network_id        = module.redpanda_network.id
 *   cloud_provider    = "aws"
 *   region            = "us-west-2"
 *   cluster_type      = "dedicated"
 *   connection_type   = "public"
 *   throughput_tier   = "tier-1-aws"
 *   zones             = ["us-west-2a", "us-west-2b", "us-west-2c"]
 *   allow_deletion    = false
 *
 *   tags = {
 *     Environment = "production"
 *     Team        = "data-platform"
 *   }
 * }
 * ```
 *
 * ### BYOC Cluster with Custom Configuration
 *
 * ```hcl
 * module "redpanda_cluster_byoc" {
 *   source = "../../modules/orchestration/redpanda/cluster"
 *
 *   name              = "byoc-cluster"
 *   resource_group_id = module.redpanda_rg.id
 *   network_id        = module.redpanda_network.id
 *   cloud_provider    = "aws"
 *   region            = "us-east-1"
 *   cluster_type      = "byoc"
 *   connection_type   = "private"
 *   throughput_tier   = "tier-1-aws"
 *   zones             = ["us-east-1a", "us-east-1b", "us-east-1c"]
 *   allow_deletion    = true
 *
 *   cluster_configuration = {
 *     enable_shadow_linking                = true
 *     schema_registry_enable_authorization = true
 *   }
 *
 *   aws_private_link = {
 *     enabled         = true
 *     connect_console = true
 *     allowed_principals = ["arn:aws:iam::123456789012:root"]
 *   }
 * }
 * ```
 */

resource "redpanda_cluster" "this" {
  name              = var.name
  resource_group_id = var.resource_group_id
  network_id        = var.network_id
  cloud_provider    = var.cloud_provider
  region            = var.region
  cluster_type      = var.cluster_type
  connection_type   = var.connection_type
  throughput_tier   = var.throughput_tier
  zones             = var.zones
  allow_deletion    = var.allow_deletion
  redpanda_version  = var.redpanda_version
  tags              = var.tags

  # Cluster configuration - object attribute
  cluster_configuration = var.cluster_configuration != null ? {
    custom_properties_json = jsonencode(var.cluster_configuration)
  } : null

  # AWS PrivateLink configuration - object attribute
  aws_private_link = var.aws_private_link

  # Azure Private Link configuration - object attribute
  azure_private_link = var.azure_private_link

  # GCP Private Service Connect configuration - object attribute
  gcp_private_service_connect = var.gcp_private_service_connect

  # Maintenance window configuration - object attribute
  maintenance_window_config = var.maintenance_window != null ? {
    day_hour = var.maintenance_window.day_of_week != null ? {
      day_of_week = var.maintenance_window.day_of_week
      hour_of_day = var.maintenance_window.hour_of_day
    } : null
  } : null
}

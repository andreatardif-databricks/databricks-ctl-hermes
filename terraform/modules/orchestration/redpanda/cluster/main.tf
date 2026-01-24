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

  # Cluster configuration
  dynamic "cluster_configuration" {
    for_each = var.cluster_configuration != null ? [1] : []
    content {
      custom_properties_json = jsonencode(var.cluster_configuration)
    }
  }

  # AWS PrivateLink configuration
  dynamic "aws_private_link" {
    for_each = var.aws_private_link != null ? [var.aws_private_link] : []
    content {
      enabled            = aws_private_link.value.enabled
      connect_console    = aws_private_link.value.connect_console
      allowed_principals = aws_private_link.value.allowed_principals
    }
  }

  # Azure Private Link configuration
  dynamic "azure_private_link" {
    for_each = var.azure_private_link != null ? [var.azure_private_link] : []
    content {
      enabled               = azure_private_link.value.enabled
      connect_console       = azure_private_link.value.connect_console
      allowed_subscriptions = azure_private_link.value.allowed_subscriptions
    }
  }

  # GCP Private Service Connect configuration
  dynamic "gcp_private_service_connect" {
    for_each = var.gcp_private_service_connect != null ? [var.gcp_private_service_connect] : []
    content {
      enabled               = gcp_private_service_connect.value.enabled
      global_access_enabled = gcp_private_service_connect.value.global_access_enabled
      dynamic "consumer_accept_list" {
        for_each = gcp_private_service_connect.value.consumer_accept_list
        content {
          source = consumer_accept_list.value.source
        }
      }
    }
  }

  # Maintenance window configuration
  dynamic "maintenance_window_config" {
    for_each = var.maintenance_window != null ? [var.maintenance_window] : []
    content {
      dynamic "day_hour" {
        for_each = maintenance_window.value.day_of_week != null ? [1] : []
        content {
          day_of_week = maintenance_window.value.day_of_week
          hour_of_day = maintenance_window.value.hour_of_day
        }
      }
    }
  }

  # Timeouts
  dynamic "timeouts" {
    for_each = var.timeouts != null ? [var.timeouts] : []
    content {
      create = timeouts.value.create
      update = timeouts.value.update
      delete = timeouts.value.delete
    }
  }
}

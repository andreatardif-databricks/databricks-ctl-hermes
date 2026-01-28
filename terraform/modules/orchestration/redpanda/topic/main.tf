/**
 * # Redpanda Topic Module
 *
 * This module creates a Kafka topic in a Redpanda cluster.
 *
 * ## Usage
 *
 * ```hcl
 * module "redpanda_topic" {
 *   source = "../../modules/orchestration/redpanda/topic"
 *
 *   name               = "user-events"
 *   cluster_api_url    = module.redpanda_cluster.cluster_api_url
 *   partition_count    = 12
 *   replication_factor = 3
 *   allow_deletion     = true
 *
 *   configuration = {
 *     "cleanup.policy" = "delete"
 *     "retention.ms"   = "604800000"  # 7 days
 *     "segment.bytes"  = "1073741824" # 1GB
 *   }
 * }
 * ```
 */

resource "redpanda_topic" "this" {
  name               = var.name
  cluster_api_url    = var.cluster_api_url
  partition_count    = var.partition_count
  replication_factor = var.replication_factor
  allow_deletion     = var.allow_deletion
  configuration      = var.configuration
}

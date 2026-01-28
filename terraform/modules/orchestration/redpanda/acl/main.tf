/**
 * # Redpanda ACL Module
 *
 * This module creates an Access Control List (ACL) in a Redpanda cluster.
 *
 * ## Usage
 *
 * ### Topic-level ACL
 *
 * ```hcl
 * module "topic_read_acl" {
 *   source = "../../modules/orchestration/redpanda/acl"
 *
 *   resource_type         = "TOPIC"
 *   resource_name         = "user-events"
 *   resource_pattern_type = "LITERAL"
 *   principal             = "User:application-user"
 *   host                  = "*"
 *   operation             = "READ"
 *   permission_type       = "ALLOW"
 *   cluster_api_url       = module.redpanda_cluster.cluster_api_url
 *   allow_deletion        = true
 * }
 * ```
 *
 * ### Cluster-level ACL
 *
 * ```hcl
 * module "cluster_admin_acl" {
 *   source = "../../modules/orchestration/redpanda/acl"
 *
 *   resource_type         = "CLUSTER"
 *   resource_name         = "kafka-cluster"
 *   resource_pattern_type = "LITERAL"
 *   principal             = "User:admin-user"
 *   host                  = "*"
 *   operation             = "ALL"
 *   permission_type       = "ALLOW"
 *   cluster_api_url       = module.redpanda_cluster.cluster_api_url
 * }
 * ```
 */

resource "redpanda_acl" "this" {
  resource_type         = var.resource_type
  resource_name         = var.resource_name
  resource_pattern_type = var.resource_pattern_type
  principal             = var.principal
  host                  = var.host
  operation             = var.operation
  permission_type       = var.permission_type
  cluster_api_url       = var.cluster_api_url
  allow_deletion        = var.allow_deletion
}

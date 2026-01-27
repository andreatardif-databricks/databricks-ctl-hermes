/**
 * # Redpanda Schema Registry ACL Module
 *
 * This module creates an Access Control List (ACL) for Redpanda Schema Registry resources.
 *
 * ## Usage
 *
 * ### Subject-level ACL
 *
 * ```hcl
 * module "schema_read_acl" {
 *   source = "../../modules/orchestration/redpanda/schema_registry_acl"
 *
 *   cluster_id     = module.redpanda_cluster.id
 *   principal      = "User:application-user"
 *   resource_type  = "SUBJECT"
 *   resource_name  = "user-value"
 *   pattern_type   = "LITERAL"
 *   host           = "*"
 *   operation      = "READ"
 *   permission     = "ALLOW"
 *   username       = module.redpanda_user.name
 *   password       = var.user_password
 *   allow_deletion = true
 * }
 * ```
 *
 * ### Registry-wide ACL
 *
 * ```hcl
 * module "schema_registry_admin" {
 *   source = "../../modules/orchestration/redpanda/schema_registry_acl"
 *
 *   cluster_id    = module.redpanda_cluster.id
 *   principal     = "User:admin-user"
 *   resource_type = "REGISTRY"
 *   resource_name = "*"
 *   pattern_type  = "LITERAL"
 *   host          = "*"
 *   operation     = "ALL"
 *   permission    = "ALLOW"
 *   username      = module.admin_user.name
 *   password      = var.admin_password
 * }
 * ```
 */

resource "redpanda_schema_registry_acl" "this" {
  cluster_id     = var.cluster_id
  principal      = var.principal
  resource_type  = var.resource_type
  resource_name  = var.resource_name
  pattern_type   = var.pattern_type
  host           = var.host
  operation      = var.operation
  permission     = var.permission
  username       = var.username
  password       = var.password
  allow_deletion = var.allow_deletion
}

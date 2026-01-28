/**
 * # Redpanda Role Assignment Module
 *
 * This module assigns an existing Redpanda role to a principal (user).
 *
 * ## Usage
 *
 * ```hcl
 * module "developer_assignment" {
 *   source = "../../modules/orchestration/redpanda/role_assignment"
 *
 *   role_name       = module.developer_role.name
 *   principal       = module.redpanda_user.name
 *   cluster_api_url = module.redpanda_cluster.cluster_api_url
 * }
 * ```
 *
 * ## Notes
 *
 * - The role must already exist before assignment
 * - Principal should be specified as just the username (e.g., "john.doe")
 * - The "User:" prefix is automatically handled by the resource
 * - A user can have multiple role assignments simultaneously
 */

resource "redpanda_role_assignment" "this" {
  role_name       = var.role_name
  principal       = var.principal
  cluster_api_url = var.cluster_api_url
}

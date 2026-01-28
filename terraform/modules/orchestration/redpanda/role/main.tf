/**
 * # Redpanda Role Module
 *
 * This module creates a role in a Redpanda cluster for RBAC management.
 *
 * ## Availability
 *
 * RBAC is available for BYOC and Dedicated clusters. Not available for Serverless clusters.
 *
 * ## Usage
 *
 * ```hcl
 * module "developer_role" {
 *   source = "../../modules/orchestration/redpanda/role"
 *
 *   name            = "developer"
 *   cluster_api_url = module.redpanda_cluster.cluster_api_url
 *   allow_deletion  = true
 * }
 * ```
 *
 * ## Important
 *
 * - Roles cannot be renamed once created
 * - When a role is deleted (with allow_deletion = true), all ACLs and user assignments are automatically removed
 * - Use descriptive names that clearly indicate purpose
 */

resource "redpanda_role" "this" {
  name            = var.name
  cluster_api_url = var.cluster_api_url
  allow_deletion  = var.allow_deletion
}

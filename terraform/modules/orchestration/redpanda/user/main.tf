/**
 * # Redpanda User Module
 *
 * This module creates a user in a Redpanda cluster for SASL authentication.
 *
 * ## Usage
 *
 * ```hcl
 * module "redpanda_user" {
 *   source = "../../modules/orchestration/redpanda/user"
 *
 *   name            = "application-user"
 *   password        = var.user_password # Store in secrets manager
 *   mechanism       = "scram-sha-256"
 *   cluster_api_url = module.redpanda_cluster.cluster_api_url
 *   allow_deletion  = true
 * }
 * ```
 *
 * ## Security Considerations
 *
 * - Passwords are marked sensitive but stored in Terraform state
 * - Use a secure state backend (e.g., S3 with encryption)
 * - Consider using external secret management and passing passwords at runtime
 */

resource "redpanda_user" "this" {
  name            = var.name
  password        = var.password
  mechanism       = var.mechanism
  cluster_api_url = var.cluster_api_url
  allow_deletion  = var.allow_deletion
}

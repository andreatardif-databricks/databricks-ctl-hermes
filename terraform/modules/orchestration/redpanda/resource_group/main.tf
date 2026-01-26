/**
 * # Redpanda Resource Group Module
 *
 * This module creates a Redpanda Cloud resource group. A resource group is a logical
 * container for organizing related Redpanda resources like networks and clusters.
 *
 * ## Usage
 *
 * ```hcl
 * module "redpanda_rg" {
 *   source = "../../modules/orchestration/redpanda/resource_group"
 *
 *   name = "production-resource-group"
 *
 *   common_tags = {
 *     Environment = "production"
 *     ManagedBy   = "terraform"
 *   }
 * }
 * ```
 */

resource "redpanda_resource_group" "this" {
  name = var.name
}

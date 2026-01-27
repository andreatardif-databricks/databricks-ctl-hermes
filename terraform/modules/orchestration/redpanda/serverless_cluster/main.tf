/**
 * # Redpanda Serverless Cluster Module
 *
 * This module creates a Redpanda Cloud serverless cluster. Serverless clusters provide
 * automatic scaling and simplified operations without managing infrastructure.
 *
 * ## Usage
 *
 * ```hcl
 * module "redpanda_serverless" {
 *   source = "../../modules/orchestration/redpanda/serverless_cluster"
 *
 *   name              = "serverless-cluster"
 *   resource_group_id = module.redpanda_rg.id
 *   serverless_region = "pro-us-east-1"
 * }
 * ```
 *
 * ## Limitations
 *
 * Serverless on GCP is currently in beta. Contact your Redpanda account team to enable this feature.
 */

resource "redpanda_serverless_cluster" "this" {
  name              = var.name
  resource_group_id = var.resource_group_id
  serverless_region = var.serverless_region
}

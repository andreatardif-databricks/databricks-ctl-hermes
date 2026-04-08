/**
 * # Redpanda Pipeline Module
 *
 * This module creates a Redpanda Connect pipeline for declarative data streaming.
 *
 * ## Usage
 *
 * ```hcl
 * module "data_pipeline" {
 *   source = "../../modules/orchestration/redpanda/pipeline"
 *
 *   display_name    = "user-events-pipeline"
 *   description     = "Processes user events from Kafka to S3"
 *   cluster_api_url = module.redpanda_cluster.cluster_api_url
 *   state           = "running"
 *   allow_deletion  = true
 *
 *   config_yaml = <<-YAML
 *     input:
 *       kafka:
 *         addresses: [ "${module.redpanda_cluster.kafka_api.seed_brokers[0]}" ]
 *         topics: [ "user-events" ]
 *         consumer_group: "pipeline-consumer"
 *
 *     output:
 *       aws_s3:
 *         bucket: "my-data-bucket"
 *         path: "events/$${!timestamp_unix()}.json"
 *   YAML
 *
 *   resources = {
 *     memory_shares = "512Mi"
 *     cpu_shares    = "500m"
 *   }
 *
 *   tags = {
 *     Environment = "production"
 *     Team        = "data-engineering"
 *   }
 * }
 * ```
 */

resource "redpanda_pipeline" "this" {
  cluster_api_url = var.cluster_api_url
  display_name    = var.display_name
  description     = var.description
  config_yaml     = var.config_yaml
  state           = var.state
  allow_deletion  = var.allow_deletion
  resources       = var.resources
  tags            = var.tags
  timeouts        = var.timeouts

  lifecycle {
    ignore_changes = [state]
  }
}

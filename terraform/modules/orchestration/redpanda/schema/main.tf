/**
 * # Redpanda Schema Module
 *
 * This module creates a schema in the Redpanda Schema Registry.
 *
 * ## Usage
 *
 * ### Basic AVRO Schema
 *
 * ```hcl
 * module "user_schema" {
 *   source = "../../modules/orchestration/redpanda/schema"
 *
 *   cluster_id  = module.redpanda_cluster.id
 *   subject     = "user-value"
 *   schema_type = "AVRO"
 *   schema = jsonencode({
 *     type = "record"
 *     name = "User"
 *     fields = [
 *       { name = "id", type = "long" },
 *       { name = "username", type = "string" },
 *       { name = "email", type = "string" }
 *     ]
 *   })
 *   username       = module.redpanda_user.name
 *   password       = var.user_password
 *   compatibility  = "BACKWARD"
 *   allow_deletion = true
 * }
 * ```
 *
 * ### Schema with References
 *
 * ```hcl
 * module "user_event_schema" {
 *   source = "../../modules/orchestration/redpanda/schema"
 *
 *   cluster_id  = module.redpanda_cluster.id
 *   subject     = "user-events-value"
 *   schema_type = "AVRO"
 *   schema      = jsonencode({ ... })
 *   username    = module.redpanda_user.name
 *   password    = var.user_password
 *
 *   references = [
 *     {
 *       name    = "User"
 *       subject = module.user_schema.subject
 *       version = module.user_schema.version
 *     }
 *   ]
 * }
 * ```
 */

resource "redpanda_schema" "this" {
  cluster_id     = var.cluster_id
  subject        = var.subject
  schema_type    = var.schema_type
  schema         = var.schema
  username       = var.username
  password       = var.password
  compatibility  = var.compatibility
  allow_deletion = var.allow_deletion

  dynamic "references" {
    for_each = var.references
    content {
      name    = references.value.name
      subject = references.value.subject
      version = references.value.version
    }
  }
}

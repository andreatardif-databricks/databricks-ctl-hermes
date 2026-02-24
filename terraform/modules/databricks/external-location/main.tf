/**
 * # Databricks External Location Module
 *
 * Creates a Unity Catalog external location pointing to a cloud storage path
 * with optional permission grants.
 *
 * ## Purpose
 * External locations define WHERE you can access data (specific S3 bucket/prefix).
 * They reference a storage credential for authentication. Multiple external
 * locations can use the same storage credential.
 *
 * ## Usage
 * ```hcl
 * module "redpanda_external_location" {
 *   source = "../../../modules/databricks/external-location"
 *
 *   name             = "redpanda-ingest-raw"
 *   url              = "s3://redpanda-ingest-raw/"
 *   credential_name  = "redpanda-data-sandbox-read"
 *   comment          = "Redpanda data ingestion bucket"
 *   owner            = "data-eng-group"
 *   force_destroy    = false
 *
 *   grants = {
 *     "data-eng-group" = ["READ_FILES", "BROWSE"]
 *     "github-actions-sp" = ["READ_FILES", "BROWSE"]
 *   }
 *
 *   depends_on = [module.redpanda_storage_credential]
 * }
 * ```
 */

# ==============================================================================
# EXTERNAL LOCATION
# ==============================================================================

resource "databricks_external_location" "this" {
  name            = var.name
  url             = var.url
  credential_name = var.credential_name
  comment         = var.comment
  owner           = var.owner
  force_destroy   = var.force_destroy
  read_only       = var.read_only
  skip_validation = var.skip_validation
}

# ==============================================================================
# GRANTS
# ==============================================================================

locals {
  grant_entries = var.grants_list != null ? var.grants_list : [
    for principal, privileges in var.grants : {
      principal  = principal
      privileges = privileges
    }
  ]
}

moved {
  from = databricks_grants.this[0]
  to   = databricks_grants.this["default"]
}

resource "databricks_grants" "this" {
  for_each = length(local.grant_entries) > 0 ? { "default" = true } : {}

  external_location = databricks_external_location.this.id

  dynamic "grant" {
    for_each = local.grant_entries
    content {
      principal  = grant.value.principal
      privileges = grant.value.privileges
    }
  }
}

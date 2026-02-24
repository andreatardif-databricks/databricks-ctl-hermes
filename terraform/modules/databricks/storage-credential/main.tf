/**
 * # Databricks Storage Credential Module
 *
 * Creates a Unity Catalog storage credential with IAM role configuration
 * and optional permission grants.
 *
 * ## Purpose
 * Storage credentials define HOW to authenticate to cloud storage (which IAM
 * role Unity Catalog should assume). They can be reused across multiple
 * external locations.
 *
 * ## Usage
 * ```hcl
 * module "redpanda_storage_credential" {
 *   source = "../../../modules/databricks/storage-credential"
 *
 *   name         = "redpanda-data-sandbox-read"
 *   comment      = "Cross-account read access to redpanda bucket"
 *   role_arn     = "arn:aws:iam::135624721198:role/databricks-uc-storage-credential-redpanda"
 *   owner        = "data-eng-group"
 *   force_destroy = false
 *
 *   grants = {
 *     "data-eng-group" = ["CREATE_EXTERNAL_LOCATION"]
 *     "github-actions-sp" = ["READ_FILES"]
 *   }
 * }
 * ```
 */

# ==============================================================================
# STORAGE CREDENTIAL
# ==============================================================================

resource "databricks_storage_credential" "this" {
  name          = var.name
  comment       = var.comment
  owner         = var.owner
  force_destroy = var.force_destroy

  aws_iam_role {
    role_arn = var.role_arn
  }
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

  storage_credential = databricks_storage_credential.this.id

  dynamic "grant" {
    for_each = local.grant_entries
    content {
      principal  = grant.value.principal
      privileges = grant.value.privileges
    }
  }
}

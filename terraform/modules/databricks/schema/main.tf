# ==============================================================================
# DATABRICKS SCHEMA MODULE
# ==============================================================================
# Creates Databricks schemas and manages schema-level permissions

terraform {
  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.0"
    }
  }
}

locals {
  # Flatten schema grants for easier iteration
  schema_grants_flat = flatten(concat(
    # Service principal grants
    [
      for sp in var.service_principal_grants : [
        for schema_grant in sp.schema_grants : {
          key              = "${sp.service_principal_application_id}-${schema_grant.catalog_name}-${schema_grant.schema_name}"
          schema_full_name = "${schema_grant.catalog_name}.${schema_grant.schema_name}"
          principal        = sp.service_principal_application_id
          privileges       = schema_grant.privileges
        }
      ]
    ],
    # Group grants
    [
      for group in var.group_grants : [
        for schema_grant in group.schema_grants : {
          key              = "${group.group_principal_id}-${schema_grant.catalog_name}-${schema_grant.schema_name}"
          schema_full_name = "${schema_grant.catalog_name}.${schema_grant.schema_name}"
          principal        = group.group_principal_id
          privileges       = schema_grant.privileges
        }
      ]
    ]
  ))

  # Group by schema full name
  schema_grants_by_schema = {
    for schema_name, grants in {
      for grant in local.schema_grants_flat : grant.schema_full_name => grant...
    } : schema_name => grants
  }
}

# ==============================================================================
# CREATE SCHEMAS
# ==============================================================================

resource "databricks_schema" "main" {
  for_each = var.schemas

  catalog_name = each.value.catalog_name
  name         = each.value.schema_name
  comment      = each.value.comment
  metastore_id = var.metastore_id
}

# ==============================================================================
# GRANT SCHEMA PERMISSIONS
# ==============================================================================

resource "databricks_grants" "schema" {
  for_each = local.schema_grants_by_schema

  schema = each.key

  dynamic "grant" {
    for_each = each.value
    content {
      principal  = grant.value.principal
      privileges = grant.value.privileges
    }
  }

  depends_on = [databricks_schema.main]
}

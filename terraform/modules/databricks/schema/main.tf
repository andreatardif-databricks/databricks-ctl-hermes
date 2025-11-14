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
  # ==============================================================================
  # ROLE-BASED GRANTS (from permission matrix)
  # ==============================================================================
  role_based_grants = flatten([
    for schema_full_name, principals in var.schema_permissions : [
      for principal_key, role_name in principals : {
        key              = "${principal_key}-${schema_full_name}"
        schema_full_name = schema_full_name
        principal        = var.principals[principal_key]
        privileges       = var.permission_roles[role_name]
      }
      if length(var.permission_roles[role_name]) > 0
    ]
  ])

  # Group by schema full name for databricks_grants resource
  schema_grants_by_schema = {
    for schema_name, grants in {
      for grant in local.role_based_grants : grant.schema_full_name => grant...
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

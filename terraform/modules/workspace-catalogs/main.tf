# ==============================================================================
# DATABRICKS CATALOGS, SCHEMAS, AND GRANTS
# ==============================================================================

terraform {
  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.0"
    }
  }
}

locals {
  # Normalize workspace name for catalog naming (replace hyphens with underscores)
  catalog_workspace_name = replace(var.workspace_name, "-", "_")

  # Flatten schemas from catalogs
  schemas = flatten([
    for catalog_key, catalog_config in var.catalogs : [
      for schema in catalog_config.schemas : {
        key          = "${catalog_key}.${schema.name}"
        catalog_name = "${local.catalog_workspace_name}_${catalog_key}"
        schema_name  = schema.name
        comment      = schema.comment
      }
    ]
  ])

  # Flatten catalog grants for easier iteration
  catalog_grants_flat = flatten(concat(
    # Service principal grants
    [
      for sp in var.service_principal_grants : [
        for catalog_grant in sp.catalog_grants : {
          key          = "${sp.service_principal_application_id}-${catalog_grant.catalog_name}"
          catalog_name = catalog_grant.catalog_name
          principal    = sp.service_principal_application_id
          privileges   = catalog_grant.privileges
        }
      ]
    ],
    # Group grants
    [
      for group in var.group_grants : [
        for catalog_grant in group.catalog_grants : {
          key          = "${group.group_principal_id}-${catalog_grant.catalog_name}"
          catalog_name = catalog_grant.catalog_name
          principal    = group.group_principal_id
          privileges   = catalog_grant.privileges
        }
      ]
    ]
  ))

  # Group by catalog name
  catalog_grants_by_catalog = {
    for catalog_name, grants in {
      for grant in local.catalog_grants_flat : grant.catalog_name => grant...
    } : catalog_name => grants
  }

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
# CREATE CATALOGS
# ==============================================================================

resource "databricks_catalog" "main" {
  for_each = var.catalogs

  metastore_id  = var.metastore_id
  name          = "${local.catalog_workspace_name}_${each.key}"
  comment       = each.value.comment
  force_destroy = each.value.force_destroy

  isolation_mode = "ISOLATED"
  properties = {
    purpose = each.key
  }
}

# ==============================================================================
# BIND CATALOGS TO WORKSPACE
# ==============================================================================

resource "databricks_workspace_binding" "main" {
  for_each = databricks_catalog.main

  securable_name = each.value.name
  securable_type = "catalog"
  workspace_id   = var.workspace_id

  depends_on = [databricks_catalog.main]
}

# ==============================================================================
# CREATE SCHEMAS
# ==============================================================================

resource "databricks_schema" "main" {
  for_each = { for schema in local.schemas : schema.key => schema }

  catalog_name = each.value.catalog_name
  name         = each.value.schema_name
  comment      = each.value.comment
  metastore_id = var.metastore_id

  depends_on = [databricks_catalog.main]
}

# ==============================================================================
# GRANT CATALOG PERMISSIONS
# ==============================================================================

resource "databricks_grants" "catalog" {
  for_each = local.catalog_grants_by_catalog

  catalog = each.key

  dynamic "grant" {
    for_each = each.value
    content {
      principal  = grant.value.principal
      privileges = grant.value.privileges
    }
  }

  depends_on = [
    databricks_catalog.main,
    databricks_workspace_binding.main
  ]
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

  depends_on = [
    databricks_schema.main,
    databricks_grants.catalog
  ]
}

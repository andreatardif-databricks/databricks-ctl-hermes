# ==============================================================================
# DATABRICKS CATALOG MODULE
# ==============================================================================
# Creates Databricks catalogs and manages catalog-level permissions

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
  catalog_workspace_name = var.workspace_name_prefix != "" ? var.workspace_name_prefix : replace(var.workspace_name, "-", "_")

  # ==============================================================================
  # ROLE-BASED GRANTS (from permission matrix)
  # ==============================================================================
  # Grants for catalogs created by this module
  role_based_grants = flatten([
    for catalog_name, principals in var.catalog_permissions : [
      for principal_key, role_name in principals : {
        key          = "${principal_key}-${catalog_name}"
        catalog_name = catalog_name
        principal    = var.principals[principal_key]
        privileges   = var.permission_roles[role_name]
      }
      if length(var.permission_roles[role_name]) > 0
    ]
  ])

  # Grants for external catalogs (not created by this module)
  external_role_based_grants = flatten([
    for catalog_name, principals in var.external_catalog_permissions : [
      for principal_key, role_name in principals : {
        key          = "${principal_key}-${catalog_name}"
        catalog_name = catalog_name
        principal    = var.principals[principal_key]
        privileges   = var.permission_roles[role_name]
      }
      if length(var.permission_roles[role_name]) > 0
    ]
  ])

  # Group by catalog name for databricks_grants resource
  catalog_grants_by_catalog = {
    for catalog_name, grants in {
      for grant in local.role_based_grants : grant.catalog_name => grant...
    } : catalog_name => grants
  }

  # Group external catalog grants by catalog name
  external_catalog_grants_by_catalog = {
    for catalog_name, grants in {
      for grant in local.external_role_based_grants : grant.catalog_name => grant...
    } : catalog_name => grants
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
# GRANT CATALOG PERMISSIONS
# ==============================================================================

resource "databricks_grants" "catalog" {
  for_each = local.catalog_grants_by_catalog

  catalog = "${local.catalog_workspace_name}_${each.key}"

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
# GRANT EXTERNAL CATALOG PERMISSIONS
# ==============================================================================
# Grant permissions on catalogs not created by this module

resource "databricks_grants" "external_catalog" {
  for_each = local.external_catalog_grants_by_catalog

  catalog = each.key

  dynamic "grant" {
    for_each = each.value
    content {
      principal  = grant.value.principal
      privileges = grant.value.privileges
    }
  }
}

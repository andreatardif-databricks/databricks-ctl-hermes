# ==============================================================================
# DATABRICKS VOLUME MODULE
# ==============================================================================
# Creates Databricks volumes and manages volume-level permissions

locals {
  # ==============================================================================
  # ROLE-BASED GRANTS (from permission matrix)
  # ==============================================================================
  role_based_grants = flatten([
    for volume_full_name, principals in var.volume_permissions : [
      for principal_key, role_name in principals : {
        key              = join("::", [principal_key, volume_full_name])
        volume_full_name = volume_full_name
        principal        = var.principals[principal_key]
        privileges       = var.permission_roles[role_name]
      }
      if length(var.permission_roles[role_name]) > 0
    ]
  ])

  # Group by volume full name for databricks_grants resource
  volume_grants_by_volume = {
    for volume_name, grants in {
      for grant in local.role_based_grants : grant.volume_full_name => grant...
    } : volume_name => grants
  }
}

# ==============================================================================
# CREATE VOLUMES
# ==============================================================================

resource "databricks_volume" "main" {
  for_each = var.volumes

  catalog_name = each.value.catalog_name
  schema_name  = each.value.schema_name
  name         = each.value.volume_name
  volume_type  = each.value.volume_type
  comment      = each.value.comment

  # Storage location is only valid for EXTERNAL volumes
  storage_location = each.value.volume_type == "EXTERNAL" ? each.value.storage_location : null
}

# ==============================================================================
# GRANT VOLUME PERMISSIONS
# ==============================================================================

resource "databricks_grants" "volume" {
  for_each = local.volume_grants_by_volume

  volume = each.key

  dynamic "grant" {
    for_each = each.value
    content {
      principal  = grant.value.principal
      privileges = grant.value.privileges
    }
  }

  depends_on = [databricks_volume.main]
}

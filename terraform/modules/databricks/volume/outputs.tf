# ==============================================================================
# DATABRICKS VOLUME MODULE OUTPUTS
# ==============================================================================

output "volumes_created" {
  description = "Map of created volumes"
  value = {
    for key, volume in databricks_volume.main : key => {
      id           = volume.id
      catalog_name = volume.catalog_name
      schema_name  = volume.schema_name
      volume_name  = volume.name
      volume_type  = volume.volume_type
    }
  }
}

output "volume_grants_applied" {
  description = "List of volumes that have grants applied"
  value       = keys(local.volume_grants_by_volume)
}

output "volume_full_names" {
  description = "Map of volume keys to full volume names (catalog.schema.volume)"
  value = {
    for key, volume in databricks_volume.main : key => "${volume.catalog_name}.${volume.schema_name}.${volume.name}"
  }
}

output "volume_dbfs_paths" {
  description = "Map of volume keys to DBFS URIs (dbfs:/Volumes/...)"
  value = {
    for key, volume in databricks_volume.main : key => "dbfs:/Volumes/${volume.catalog_name}/${volume.schema_name}/${volume.name}"
  }
}

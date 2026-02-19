# Databricks Volume Module

This module creates Unity Catalog volumes and manages volume-level permissions using a role-based permission pattern.

## Features

- Creates MANAGED or EXTERNAL Unity Catalog volumes
- Role-based permission management (admin, read_write, read_only)
- Principal mapping for reusability across environments
- Automatic grants management

## Usage

### Basic Example - Managed Volume

```hcl
module "volumes" {
  source = "../../../modules/databricks/volume"

  volumes = {
    "libraries" = {
      catalog_name = "ctl_dev_silver"
      schema_name  = "chimeradb"
      volume_name  = "external_libraries"
      volume_type  = "MANAGED"
      comment      = "Storage for Python wheels and libraries"
    }
  }

  principals = {
    "sp:github-actions" = module.github_actions_sp.application_id
    "group:data_eng"    = data.databricks_group.data_eng.display_name
  }

  volume_permissions = {
    "ctl_dev_silver.chimeradb.external_libraries" = {
      "sp:github-actions" = "read_write"
      "group:data_eng"    = "admin"
    }
  }
}
```

### External Volume Example

```hcl
module "external_volumes" {
  source = "../../../modules/databricks/volume"

  volumes = {
    "s3-data" = {
      catalog_name     = "ctl_dev_raw"
      schema_name      = "external"
      volume_name      = "s3_data_lake"
      volume_type      = "EXTERNAL"
      storage_location = "s3://my-bucket/data/"
      comment          = "External S3 data lake"
    }
  }

  principals = {
    "group:data_eng" = data.databricks_group.data_eng.display_name
  }

  volume_permissions = {
    "ctl_dev_raw.external.s3_data_lake" = {
      "group:data_eng" = "read_write"
    }
  }
}
```

## Variables

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| volumes | Map of volumes to create | map(object) | {} | no |
| principals | Map of principal keys to IDs | map(string) | {} | no |
| volume_permissions | Permission matrix | map(map(string)) | {} | no |
| permission_roles | Role definitions | map(list(string)) | See below | no |

### Volume Object Schema

```hcl
{
  catalog_name     = string           # Catalog name
  schema_name      = string           # Schema name
  volume_name      = string           # Volume name
  volume_type      = string           # "MANAGED" or "EXTERNAL"
  comment          = optional(string) # Description
  storage_location = optional(string) # Required for EXTERNAL volumes
}
```

### Default Permission Roles

- `admin`: ["READ_VOLUME", "WRITE_VOLUME"]
- `read_write`: ["READ_VOLUME", "WRITE_VOLUME"]
- `read_only`: ["READ_VOLUME"]

## Outputs

| Name | Description |
|------|-------------|
| volumes_created | Map of created volumes with metadata |
| volume_grants_applied | List of volumes with applied grants |
| volume_full_names | Map of volume full names (catalog.schema.volume) |
| volume_dbfs_paths | Map of DBFS volume paths |

## Volume Types

### MANAGED Volumes

Unity Catalog-managed volumes where Databricks handles the storage lifecycle.

```hcl
volume_type = "MANAGED"
# storage_location not needed
```

### EXTERNAL Volumes

Volumes pointing to external storage (S3, ADLS, GCS).

```hcl
volume_type      = "EXTERNAL"
storage_location = "s3://bucket/path/"
```

## Permission Model

The module uses a role-based permission pattern:

1. **Define principals** - Map principal keys to their IDs
2. **Define volumes** - Specify volume configurations
3. **Map permissions** - Assign roles to principals per volume

This pattern provides:
- Reusability across environments
- Clear separation of concerns
- Easy permission auditing

## Dependencies

- Catalog must exist before creating volumes
- Schema must exist in the specified catalog
- Principals must be valid Databricks principals (users, groups, service principals)

## Example: Multiple Volumes

```hcl
module "data_volumes" {
  source = "../../../modules/databricks/volume"

  volumes = {
    "raw-data" = {
      catalog_name = "ctl_dev_raw"
      schema_name  = "ingest"
      volume_name  = "raw_data"
      volume_type  = "MANAGED"
      comment      = "Raw ingestion data"
    }
    "processed-data" = {
      catalog_name = "ctl_dev_silver"
      schema_name  = "processed"
      volume_name  = "processed_data"
      volume_type  = "MANAGED"
      comment      = "Processed data"
    }
  }

  principals = {
    "sp:etl"         = module.etl_sp.application_id
    "group:data_eng" = data.databricks_group.data_eng.display_name
    "group:analysts" = data.databricks_group.analysts.display_name
  }

  volume_permissions = {
    "ctl_dev_raw.ingest.raw_data" = {
      "sp:etl"         = "read_write"
      "group:data_eng" = "admin"
    }
    "ctl_dev_silver.processed.processed_data" = {
      "sp:etl"         = "read_write"
      "group:data_eng" = "admin"
      "group:analysts" = "read_only"
    }
  }
}
```

## Notes

- Volume names must be unique within a schema
- Permissions are managed via Unity Catalog grants
- For EXTERNAL volumes, ensure the storage location is accessible
- The module automatically handles volume creation and grant application order

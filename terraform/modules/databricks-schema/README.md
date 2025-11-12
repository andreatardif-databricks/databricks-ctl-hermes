# Databricks Schema Module

This module creates Databricks schemas and manages schema-level permissions.

## Features

- Create Databricks schemas
- Manage schema-level permissions (service principals and groups)

## Usage Examples

### Create schemas and grant permissions

```hcl
module "schemas" {
  source = "../../../modules/databricks-schema"

  metastore_id = var.metastore_id

  # Define schemas to create
  schemas = {
    "landing.raw" = {
      catalog_name = "ctl_dev_landing"
      schema_name  = "raw"
      comment      = "Raw data ingestion"
    }
    "landing.staging" = {
      catalog_name = "ctl_dev_landing"
      schema_name  = "staging"
      comment      = "Staging area for data processing"
    }
    "transformation.bronze" = {
      catalog_name = "ctl_dev_transformation"
      schema_name  = "bronze"
      comment      = "Bronze layer"
    }
    "transformation.silver" = {
      catalog_name = "ctl_dev_transformation"
      schema_name  = "silver"
      comment      = "Silver layer"
    }
  }

  # Grant service principal permissions
  service_principal_grants = [
    {
      service_principal_application_id = "12345678-1234-1234-1234-123456789012"
      schema_grants = [
        {
          catalog_name = "ctl_dev_landing"
          schema_name  = "raw"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_dev_transformation"
          schema_name  = "bronze"
          privileges   = ["USE_SCHEMA", "SELECT", "MODIFY"]
        }
      ]
    }
  ]

  # Grant group permissions
  group_grants = [
    {
      group_principal_id = "data-engineers"
      schema_grants = [
        {
          catalog_name = "ctl_dev_landing"
          schema_name  = "raw"
          privileges   = ["USE_SCHEMA", "SELECT"]
        }
      ]
    }
  ]
}
```

### Grant permissions to existing schemas only (without creating new schemas)

```hcl
module "schema_grants" {
  source = "../../../modules/databricks-schema"

  metastore_id = var.metastore_id

  # Don't create new schemas
  schemas = {}

  # Grant permissions to existing schemas only
  service_principal_grants = [
    {
      service_principal_application_id = "12345678-1234-1234-1234-123456789012"
      schema_grants = [
        {
          catalog_name = "existing_catalog"
          schema_name  = "existing_schema"
          privileges   = ["USE_SCHEMA", "SELECT"]
        }
      ]
    }
  ]
}
```

### Use with catalog module

```hcl
# First create catalogs
module "catalogs" {
  source = "../../../modules/databricks-catalog"

  metastore_id   = var.metastore_id
  workspace_id   = var.workspace_id
  workspace_name = var.workspace_name

  catalogs = {
    landing = {
      comment       = "Landing zone"
      force_destroy = false
    }
  }

  service_principal_grants = [
    {
      service_principal_application_id = "12345678-1234-1234-1234-123456789012"
      catalog_grants = [
        {
          catalog_name = "ctl_dev_landing"
          privileges   = ["USE_CATALOG", "CREATE_SCHEMA"]
        }
      ]
    }
  ]
}

# Then create schemas in the catalog
module "schemas" {
  source = "../../../modules/databricks-schema"

  metastore_id = var.metastore_id

  schemas = {
    "landing.raw" = {
      catalog_name = module.catalogs.catalog_names["landing"]
      schema_name  = "raw"
      comment      = "Raw data"
    }
  }

  service_principal_grants = [
    {
      service_principal_application_id = "12345678-1234-1234-1234-123456789012"
      schema_grants = [
        {
          catalog_name = module.catalogs.catalog_names["landing"]
          schema_name  = "raw"
          privileges   = ["ALL_PRIVILEGES"]
        }
      ]
    }
  ]

  depends_on = [module.catalogs]
}
```

## Input Variables

| Variable Name | Type | Required | Default | Description |
|--------------|------|----------|---------|-------------|
| `metastore_id` | string | Yes | - | Databricks metastore ID |
| `schemas` | map(object) | No | {} | Map of schemas to create |
| `service_principal_grants` | list(object) | No | [] | List of service principals and their schema permissions |
| `group_grants` | list(object) | No | [] | List of groups and their schema permissions |

## Outputs

| Output Name | Description |
|------------|-------------|
| `schemas_created` | Map of created schemas |
| `schema_grants_applied` | List of schemas with grants applied |
| `schema_full_names` | Map of schema keys to full schema names (catalog.schema) |

## Notes

1. Schemas must be created in an existing catalog
2. Full schema name format is `catalog_name.schema_name`
3. This module can be used independently to grant permissions to existing schemas without creating new ones
4. It is recommended to create catalogs first, then create schemas
5. Use `depends_on` to ensure catalogs are created before schemas

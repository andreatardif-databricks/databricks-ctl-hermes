# Databricks Catalog Module

This module creates Databricks catalogs and manages catalog-level permissions.

## Features

- Create Databricks catalogs
- Bind catalogs to workspaces
- Manage catalog-level permissions (service principals and groups)

## Usage Examples

### Create catalogs and grant permissions

```hcl
module "catalogs" {
  source = "../../../modules/databricks-catalog"

  metastore_id   = var.metastore_id
  workspace_id   = var.workspace_id
  workspace_name = var.workspace_name

  # Define catalogs to create
  catalogs = {
    landing = {
      comment       = "Landing zone for raw data"
      force_destroy = false
    }
    transformation = {
      comment       = "Transformation layer"
      force_destroy = false
    }
    presentation = {
      comment       = "Presentation layer for analytics"
      force_destroy = false
    }
  }

  # Grant service principal permissions
  service_principal_grants = [
    {
      service_principal_application_id = "12345678-1234-1234-1234-123456789012"
      catalog_grants = [
        {
          catalog_name = "ctl_dev_landing"
          privileges   = ["ALL_PRIVILEGES"]
        },
        {
          catalog_name = "ctl_dev_transformation"
          privileges   = ["USE_CATALOG", "USE_SCHEMA", "CREATE_SCHEMA"]
        }
      ]
    }
  ]

  # Grant group permissions
  group_grants = [
    {
      group_principal_id = "data-engineers"
      catalog_grants = [
        {
          catalog_name = "ctl_dev_landing"
          privileges   = ["USE_CATALOG", "USE_SCHEMA"]
        }
      ]
    }
  ]
}
```

### Grant permissions to existing catalogs only (without creating new catalogs)

```hcl
module "catalog_grants" {
  source = "../../../modules/databricks-catalog"

  metastore_id   = var.metastore_id
  workspace_id   = var.workspace_id
  workspace_name = var.workspace_name

  # Don't create new catalogs
  catalogs = {}

  # Grant permissions to existing catalogs only
  service_principal_grants = [
    {
      service_principal_application_id = "12345678-1234-1234-1234-123456789012"
      catalog_grants = [
        {
          catalog_name = "existing_catalog_name"
          privileges   = ["USE_CATALOG", "USE_SCHEMA"]
        }
      ]
    }
  ]
}
```

## Input Variables

| Variable Name | Type | Required | Default | Description |
|--------------|------|----------|---------|-------------|
| `metastore_id` | string | Yes | - | Databricks metastore ID |
| `workspace_id` | string | Yes | - | Databricks workspace ID |
| `workspace_name` | string | Yes | - | Workspace name (used for catalog naming prefix) |
| `catalogs` | map(object) | No | {} | Map of catalogs to create |
| `service_principal_grants` | list(object) | No | [] | List of service principals and their catalog permissions |
| `group_grants` | list(object) | No | [] | List of groups and their catalog permissions |

## Outputs

| Output Name | Description |
|------------|-------------|
| `catalogs_created` | Map of created catalogs |
| `catalog_grants_applied` | List of catalogs with grants applied |
| `catalog_names` | Map of catalog keys to full catalog names |

## Notes

1. Catalog names will automatically have the workspace name as a prefix (e.g., `ctl_dev_landing`)
2. Hyphens in workspace names will be converted to underscores
3. This module can be used independently to grant permissions to existing catalogs without creating new ones
4. Catalogs will be automatically bound to the specified workspace

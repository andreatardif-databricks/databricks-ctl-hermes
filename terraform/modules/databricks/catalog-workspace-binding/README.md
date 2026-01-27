# Databricks Catalog Workspace Binding Module

Binds existing Databricks catalogs to additional workspaces for cross-workspace data access.

## Use Case

When a catalog is created in one workspace (e.g., `ctl-dev`) and needs to be accessible from another workspace (e.g., `ctl-external-contractors`), this module creates the workspace binding relationship.

## Example Usage

```hcl
module "bind_transformation_catalog" {
  source = "../../../modules/databricks/catalog-workspace-binding"

  catalog_name = "ctl_dev_transformation"
  workspace_id = "3962263658962859"  # ctl-external-contractors
  binding_type = "BINDING_TYPE_READ_ONLY"
}
```

## Notes

- The catalog must already exist in the Unity Catalog metastore
- Both workspaces must be attached to the same metastore
- This module only creates the binding; permissions must be granted separately using the schema module or databricks_grants resources
- Run this from the workspace that owns the catalog (where the catalog was created)

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| catalog_name | Name of the catalog to bind | string | - | yes |
| workspace_id | Workspace ID to bind the catalog to | string | - | yes |
| binding_type | Type of binding (READ_WRITE or READ_ONLY) | string | BINDING_TYPE_READ_WRITE | no |

## Outputs

| Name | Description |
|------|-------------|
| catalog_name | Name of the bound catalog |
| workspace_id | Workspace ID the catalog is bound to |
| binding_type | Type of binding applied |

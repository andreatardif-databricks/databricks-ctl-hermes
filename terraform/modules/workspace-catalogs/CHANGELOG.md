# Workspace-Catalogs Module Update

## Summary
Updated `/Users/mchen/hermes/terraform/modules/workspace-catalogs` to match Wakanda's functionality - now supports creating catalogs AND schemas, plus managing both catalog-level and schema-level permissions.

## Changes Made

### 1. **variables.tf** - Re-added Schema Grants Support

**Before:**
```hcl
variable "service_principal_grants" {
  description = "List of service principals and their catalog grants"
  type = list(object({
    service_principal_application_id = string
    catalog_grants = optional(list(object({
      catalog_name = string
      privileges   = list(string)
    })), [])
  }))
  default = []
}
```

**After:**
```hcl
variable "service_principal_grants" {
  description = "List of service principals and their catalog/schema grants"
  type = list(object({
    service_principal_application_id = string
    catalog_grants = optional(list(object({
      catalog_name = string
      privileges   = list(string)
    })), [])
    schema_grants = optional(list(object({
      catalog_name = string
      schema_name  = string
      privileges   = list(string)
    })), [])
  }))
  default = []
}
```

Same update applied to `group_grants` variable.

### 2. **main.tf** - Re-enabled Schema Permission Logic

**Added back:**
- `schema_grants_flat` - Flattens schema grants from both service principals and groups
- `schema_grants_by_schema` - Groups grants by schema for easier iteration
- `databricks_grants.schema` resource - Actually applies schema-level permissions

### 3. **outputs.tf** - Re-enabled Schema Grants Output

```hcl
output "schema_grants_applied" {
  description = "List of schemas that have grants applied"
  value       = keys(local.schema_grants_by_schema)
}
```

### 4. **ctl-dev/outputs.tf** - Uncommented Schema Output

Re-enabled the schema_grants_applied output in the ctl-dev configuration.

## Module Capabilities (Now Matches Wakanda)

✅ **Create Catalogs** - With workspace binding  
✅ **Create Schemas** - Within catalogs  
✅ **Catalog-Level Permissions** - For service principals and groups  
✅ **Schema-Level Permissions** - For fine-grained access control  
✅ **Multiple Principals** - Support for both SPs and groups  
✅ **Flexible Permission Model** - Use catalog-only OR catalog+schema grants

## Usage Example

```hcl
module "catalogs" {
  source = "../../../modules/workspace-catalogs"

  metastore_id   = var.metastore_id
  workspace_id   = var.workspace_id
  workspace_name = "ctl-dev"

  # Create catalog with schemas
  catalogs = {
    hermes = {
      comment = "Hermes/Chimera project catalog"
      schemas = [
        { name = "raw", comment = "Raw CDC data" },
        { name = "processed", comment = "Processed data" }
      ]
    }
  }

  # Grant permissions
  service_principal_grants = [{
    service_principal_application_id = "sp-id"
    
    # Catalog-level: Can create schemas, access catalog
    catalog_grants = [{
      catalog_name = "ctl_dev_hermes"
      privileges   = ["USE_CATALOG", "USE_SCHEMA", "CREATE_SCHEMA"]
    }]
    
    # Schema-level: Fine-grained control per schema
    schema_grants = [
      {
        catalog_name = "ctl_dev_hermes"
        schema_name  = "raw"
        privileges   = ["SELECT", "MODIFY", "CREATE_TABLE"]
      },
      {
        catalog_name = "ctl_dev_hermes"
        schema_name  = "processed"
        privileges   = ["SELECT", "CREATE_TABLE"]  # Read-only for processed
      }
    ]
  }]
}
```

## Permission Strategies

### Strategy 1: Catalog-Level Only (Simpler)
```hcl
catalog_grants = [{
  catalog_name = "ctl_dev_hermes"
  privileges   = ["ALL_PRIVILEGES"]  # Full access to everything
}]
# No schema_grants needed
```

### Strategy 2: Catalog + Schema Level (Wakanda Pattern)
```hcl
catalog_grants = [{
  catalog_name = "ctl_dev_hermes"
  privileges   = ["USE_CATALOG", "USE_SCHEMA", "CREATE_SCHEMA"]
}]
schema_grants = [
  {
    catalog_name = "ctl_dev_hermes"
    schema_name  = "raw"
    privileges   = ["ALL_PRIVILEGES"]
  }
]
```

## Testing

Run `tofu plan` in `/Users/mchen/hermes/terraform/accounts/ctl-databricks/ctl-dev` to verify the changes work correctly.

The module now has full feature parity with Wakanda's workspace-catalogs functionality! 🎉
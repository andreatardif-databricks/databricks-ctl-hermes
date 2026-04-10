# Databricks Permissions Management Refactor Proposal

## Problem Statement

### Current Situation

Our Databricks catalog and schema permission management uses a **principal-centric nested structure** where each service principal and group contains a list of all their catalog/schema grants:

```hcl
service_principal_grants = [
  {
    service_principal_application_id = "sp-github-actions"
    catalog_grants = [
      { catalog_name = "ctl_dev_raw",    privileges = ["ALL_PRIVILEGES"] },
      { catalog_name = "ctl_dev_bronze", privileges = ["ALL_PRIVILEGES"] },
      { catalog_name = "ctl_dev_silver", privileges = ["ALL_PRIVILEGES"] }
    ]
  }
]

group_grants = [
  {
    group_principal_id = "group-data-eng"
    catalog_grants = [
      { catalog_name = "ctl_dev_raw",    privileges = ["ALL_PRIVILEGES"] },
      { catalog_name = "ctl_dev_bronze", privileges = ["ALL_PRIVILEGES"] },
      { catalog_name = "ctl_dev_silver", privileges = ["ALL_PRIVILEGES"] }
    ]
  }
]
```

### The Scaling Problem

This approach leads to **exponential configuration growth**:

```
Configuration Size = N principals × M catalogs × P schemas

Current:
- 2 principals × 3 catalogs = 6 grant blocks (18 lines)

At scale:
- 10 principals × 10 catalogs × 20 schemas = 2,000 grant blocks (6,000+ lines)
```

### Specific Pain Points

1. **Massive Duplication**: Same privilege sets repeated across multiple principals
2. **Hard to Audit**: "Which principals have access to catalog X?" requires scanning entire file
3. **Error-Prone**: Copy-paste mistakes when adding new principals/catalogs
4. **Poor Git Diffs**: Adding one principal to one catalog shows 50+ line changes
5. **Maintenance Burden**: Changing a privilege pattern requires updating N principal blocks
6. **No Role Abstraction**: "Admin" permissions must be spelled out everywhere

### Current Architecture Diagram

```
┌─────────────────────────────────────────────────────────────┐
│ catalogs.tf (Configuration File)                            │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  service_principal_grants = [                               │
│    {                                                         │
│      sp_id = "github-actions"                               │
│      catalog_grants = [                                     │
│        { catalog: "raw",    privs: ["ALL"] }   ◄────┐      │
│        { catalog: "bronze", privs: ["ALL"] }        │      │
│        { catalog: "silver", privs: ["ALL"] }        │      │
│      ]                                                      │
│    }                                                        │
│  ]                                               Duplication│
│                                                             │
│  group_grants = [                                           │
│    {                                                        │
│      group_id = "data-eng"                                  │
│      catalog_grants = [                                     │
│        { catalog: "raw",    privs: ["ALL"] }   ◄────┘      │
│        { catalog: "bronze", privs: ["ALL"] }               │
│        { catalog: "silver", privs: ["ALL"] }               │
│      ]                                                      │
│    }                                                        │
│  ]                                                          │
│                                                             │
└─────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌─────────────────────────────────────────────────────────────┐
│ Module: Flatten & Group by Catalog                          │
├─────────────────────────────────────────────────────────────┤
│  catalog_grants_flat = flatten(...)                         │
│  catalog_grants_by_catalog = group_by(...)                  │
└─────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌─────────────────────────────────────────────────────────────┐
│ databricks_grants Resources                                  │
├─────────────────────────────────────────────────────────────┤
│  grants["raw"]    → {github-actions: ALL, data-eng: ALL}    │
│  grants["bronze"] → {github-actions: ALL, data-eng: ALL}    │
│  grants["silver"] → {github-actions: ALL, data-eng: ALL}    │
└─────────────────────────────────────────────────────────────┘
```

---

## Proposed Solution: Role-Based Permission Maps

### Core Concepts

1. **Role Definitions**: Define privilege sets once as reusable templates
2. **Permission Matrix**: Flat map structure showing catalog → principal → role assignments
3. **Principal Registry**: Centralized mapping of principal keys to IDs
4. **Catalog-Centric View**: Organize by securable (catalog/schema) rather than by principal

### Architecture Overview

```
┌──────────────────────────────────────────────────────────────┐
│ 1. DEFINE ROLES (Once, Reusable)                            │
├──────────────────────────────────────────────────────────────┤
│  permission_roles = {                                        │
│    "admin"      → ["ALL_PRIVILEGES"]                        │
│    "read_write" → ["USE_CATALOG", "SELECT", "MODIFY"]       │
│    "read_only"  → ["USE_CATALOG", "SELECT"]                 │
│    "etl"        → ["USE_CATALOG", "CREATE", "MODIFY"]       │
│  }                                                           │
└──────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌──────────────────────────────────────────────────────────────┐
│ 2. MAP PRINCIPALS (Resolved IDs)                            │
├──────────────────────────────────────────────────────────────┤
│  principals = {                                              │
│    "sp:github-actions" → "abc-123-def"                      │
│    "group:data_eng"    → "grp-456-xyz"                      │
│    "group:analysts"    → "grp-789-abc"                      │
│  }                                                           │
└──────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌──────────────────────────────────────────────────────────────┐
│ 3. PERMISSION MATRIX (Catalog → Principal → Role)          │
├──────────────────────────────────────────────────────────────┤
│  catalog_permissions = {                                     │
│    "ctl_dev_raw" = {                                        │
│      "sp:github-actions" → "admin"                          │
│      "group:data_eng"    → "admin"                          │
│      "group:analysts"    → "read_only"                      │
│    }                                                         │
│    "ctl_dev_bronze" = {                                     │
│      "sp:github-actions" → "admin"                          │
│      "group:data_eng"    → "admin"                          │
│      "group:analysts"    → "read_only"                      │
│    }                                                         │
│    "ctl_dev_silver" = {                                     │
│      "sp:github-actions" → "admin"                          │
│      "group:data_eng"    → "admin"                          │
│      "group:analysts"    → "read_write"  ◄─ Different!     │
│    }                                                         │
│  }                                                           │
└──────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌──────────────────────────────────────────────────────────────┐
│ 4. MODULE PROCESSING (Expand Roles)                         │
├──────────────────────────────────────────────────────────────┤
│  catalog_grants = flatten([                                  │
│    for catalog, principals in catalog_permissions :          │
│      for principal_key, role in principals : {               │
│        catalog    = catalog                                  │
│        principal  = principals[principal_key]                │
│        privileges = permission_roles[role].catalog_privileges│
│      }                                                       │
│  ])                                                          │
└──────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌──────────────────────────────────────────────────────────────┐
│ 5. DATABRICKS RESOURCES                                      │
├──────────────────────────────────────────────────────────────┤
│  databricks_grants.catalog["ctl_dev_raw"]                   │
│    → github-actions: ALL_PRIVILEGES                          │
│    → data_eng:       ALL_PRIVILEGES                          │
│    → analysts:       USE_CATALOG, SELECT                     │
└──────────────────────────────────────────────────────────────┘
```

### Side-by-Side Comparison

#### Current Approach
```hcl
# To add a new catalog, must update EVERY principal block
service_principal_grants = [
  {
    service_principal_application_id = "sp-1"
    catalog_grants = [
      { catalog_name = "raw",    privileges = ["ALL_PRIVILEGES"] },
      { catalog_name = "bronze", privileges = ["ALL_PRIVILEGES"] },
      { catalog_name = "silver", privileges = ["ALL_PRIVILEGES"] },
      { catalog_name = "gold",   privileges = ["ALL_PRIVILEGES"] },  # NEW
    ]
  }
]

group_grants = [
  {
    group_principal_id = "group-1"
    catalog_grants = [
      { catalog_name = "raw",    privileges = ["ALL_PRIVILEGES"] },
      { catalog_name = "bronze", privileges = ["ALL_PRIVILEGES"] },
      { catalog_name = "silver", privileges = ["ALL_PRIVILEGES"] },
      { catalog_name = "gold",   privileges = ["ALL_PRIVILEGES"] },  # NEW
    ]
  },
  {
    group_principal_id = "group-2"
    catalog_grants = [
      { catalog_name = "raw",    privileges = ["USE_CATALOG", "SELECT"] },
      { catalog_name = "bronze", privileges = ["USE_CATALOG", "SELECT"] },
      { catalog_name = "silver", privileges = ["USE_CATALOG", "SELECT"] },
      { catalog_name = "gold",   privileges = ["USE_CATALOG", "SELECT"] },  # NEW
    ]
  }
]

# Result: 4 changes needed for 1 new catalog with 3 principals
```

#### Proposed Approach
```hcl
# To add a new catalog, add ONE block
catalog_permissions = {
  "ctl_dev_raw"    = { "sp:gh-actions" = "admin", "group:eng" = "admin", "group:analysts" = "read_only" }
  "ctl_dev_bronze" = { "sp:gh-actions" = "admin", "group:eng" = "admin", "group:analysts" = "read_only" }
  "ctl_dev_silver" = { "sp:gh-actions" = "admin", "group:eng" = "admin", "group:analysts" = "read_only" }
  "ctl_dev_gold"   = { "sp:gh-actions" = "admin", "group:eng" = "admin", "group:analysts" = "read_only" }  # NEW
}

# Result: 1 change needed for 1 new catalog with 3 principals
```

---

## Implementation Details

### 1. Module Variable Changes

**New variables to add:**

```hcl
# modules/databricks/catalog/variables.tf

variable "permission_roles" {
  description = "Reusable permission role definitions"
  type = map(object({
    catalog_privileges = list(string)
    schema_privileges  = list(string)  # For schema module
  }))
  default = {
    admin = {
      catalog_privileges = ["ALL_PRIVILEGES"]
      schema_privileges  = []
    }
    read_write = {
      catalog_privileges = ["USE_CATALOG", "USE_SCHEMA", "SELECT", "MODIFY", "CREATE"]
      schema_privileges  = ["USE_SCHEMA", "SELECT", "MODIFY", "CREATE"]
    }
    read_only = {
      catalog_privileges = ["USE_CATALOG", "USE_SCHEMA", "SELECT"]
      schema_privileges  = ["USE_SCHEMA", "SELECT"]
    }
    etl = {
      catalog_privileges = ["USE_CATALOG", "USE_SCHEMA", "SELECT", "MODIFY", "CREATE", "EXECUTE"]
      schema_privileges  = ["USE_SCHEMA", "SELECT", "MODIFY", "CREATE", "EXECUTE"]
    }
  }
}

variable "principals" {
  description = "Map of principal keys to their resolved IDs"
  type        = map(string)
  default     = {}
  
  # Example:
  # {
  #   "sp:github-actions"    = "abc-123-def"
  #   "group:data_eng"       = "grp-456-xyz"
  #   "group:analysts"       = "grp-789-abc"
  #   "sp:etl-service"       = "sp-111-222"
  # }
}

variable "catalog_permissions" {
  description = "Permission matrix: catalog_name -> principal_key -> role_name"
  type        = map(map(string))
  default     = {}
  
  # Example:
  # {
  #   "ctl_dev_raw" = {
  #     "sp:github-actions" = "admin"
  #     "group:data_eng"    = "admin"
  #     "group:analysts"    = "read_only"
  #   }
  # }
}

# DEPRECATED - Keep for backward compatibility during migration
variable "service_principal_grants" {
  description = "[DEPRECATED] Use catalog_permissions instead"
  type = list(object({
    service_principal_application_id = string
    catalog_grants = optional(list(object({
      catalog_name = string
      privileges   = list(string)
    })), [])
  }))
  default = []
}

variable "group_grants" {
  description = "[DEPRECATED] Use catalog_permissions instead"
  type = list(object({
    group_principal_id = string
    catalog_grants = optional(list(object({
      catalog_name = string
      privileges   = list(string)
    })), [])
  }))
  default = []
}
```

### 2. Module Logic Changes

**Simplified flattening in `modules/databricks/catalog/main.tf`:**

```hcl
locals {
  # NEW: Role-based grants (from permission matrix)
  role_based_grants = flatten([
    for catalog_name, principals in var.catalog_permissions : [
      for principal_key, role_name in principals : {
        catalog_name = catalog_name
        principal    = var.principals[principal_key]
        privileges   = var.permission_roles[role_name].catalog_privileges
      }
      if length(var.permission_roles[role_name].catalog_privileges) > 0
    ]
  ])

  # OLD: Legacy grants (for backward compatibility)
  legacy_grants = flatten(concat(
    [
      for sp in var.service_principal_grants : [
        for catalog_grant in sp.catalog_grants : {
          catalog_name = catalog_grant.catalog_name
          principal    = sp.service_principal_application_id
          privileges   = catalog_grant.privileges
        }
      ]
    ],
    [
      for group in var.group_grants : [
        for catalog_grant in group.catalog_grants : {
          catalog_name = catalog_grant.catalog_name
          principal    = group.group_principal_id
          privileges   = catalog_grant.privileges
        }
      ]
    ]
  ))

  # Combine both (during migration) or use only role_based_grants after migration
  all_grants = concat(local.role_based_grants, local.legacy_grants)

  # Group by catalog for databricks_grants resource
  catalog_grants_by_catalog = {
    for catalog_name, grants in {
      for grant in local.all_grants : grant.catalog_name => grant...
    } : catalog_name => grants
  }
}
```

### 3. Usage Example

**In `terraform/accounts/ctl-databricks/ctl-dev/catalogs.tf`:**

```hcl
locals {
  # Define principals once
  databricks_principals = {
    "sp:github-actions-hermes" = module.github_actions_service_principal.application_id
    "sp:etl-service"           = module.etl_service_principal.application_id
    "group:data_eng"           = data.databricks_group.data_eng.id
    "group:analysts"           = data.databricks_group.analysts.id
    "group:data_science"       = data.databricks_group.data_science.id
  }

  # Define permission matrix (easy to read and audit)
  dev_catalog_permissions = {
    "ctl_dev_raw" = {
      "sp:github-actions-hermes" = "admin"
      "sp:etl-service"           = "etl"
      "group:data_eng"           = "admin"
      "group:analysts"           = "read_only"
      "group:data_science"       = "read_only"
    }
    "ctl_dev_bronze" = {
      "sp:github-actions-hermes" = "admin"
      "sp:etl-service"           = "etl"
      "group:data_eng"           = "admin"
      "group:analysts"           = "read_only"
      "group:data_science"       = "read_only"
    }
    "ctl_dev_silver" = {
      "sp:github-actions-hermes" = "admin"
      "sp:etl-service"           = "read_write"
      "group:data_eng"           = "admin"
      "group:analysts"           = "read_write"
      "group:data_science"       = "read_write"
    }
  }
}

module "catalog_permissions" {
  source = "../../../modules/databricks/catalog"

  metastore_id   = var.metastore_id
  workspace_id   = var.workspace_id
  workspace_name = var.workspace_name

  catalogs = {
    "ctl_dev_raw"    = { comment = "Raw data catalog" }
    "ctl_dev_bronze" = { comment = "Bronze layer catalog" }
    "ctl_dev_silver" = { comment = "Silver layer catalog" }
  }

  # Pass role-based configuration
  principals           = local.databricks_principals
  catalog_permissions  = local.dev_catalog_permissions

  depends_on = [
    module.github_actions_service_principal,
    module.etl_service_principal
  ]
}
```

---

## Benefits Analysis

### Quantitative Benefits

| Metric | Current Approach | Proposed Approach | Improvement |
|--------|------------------|-------------------|-------------|
| **Lines per catalog** | 3N (N principals) | 1 line | 66-90% reduction |
| **Lines per principal** | 3M (M catalogs) | 1 map entry | 66-90% reduction |
| **Changes to add catalog** | N principal blocks | 1 map entry | N× faster |
| **Changes to add principal** | M catalog grants | 1 line per catalog | M× faster |
| **Privilege change** | Update N principals | Update 1 role | N× faster |

### Qualitative Benefits

#### 1. **Improved Readability**
- **Before**: "Scan 200 lines to find who has access to `bronze` catalog"
- **After**: Look at `catalog_permissions["ctl_dev_bronze"]` map

#### 2. **Better Git Diffs**
```diff
# Before (adding new principal)
+ service_principal_grants = [
+   {
+     service_principal_application_id = "new-sp"
+     catalog_grants = [
+       { catalog_name = "raw",    privileges = ["ALL_PRIVILEGES"] },
+       { catalog_name = "bronze", privileges = ["ALL_PRIVILEGES"] },
+       { catalog_name = "silver", privileges = ["ALL_PRIVILEGES"] },
+     ]
+   }
+ ]

# After (adding new principal)
+ locals {
+   databricks_principals = {
+     # ...existing...
+     "sp:new-service" = module.new_service_principal.application_id
+   }
+ }
+ 
+ "ctl_dev_raw"    = { ..., "sp:new-service" = "admin" }
+ "ctl_dev_bronze" = { ..., "sp:new-service" = "admin" }
+ "ctl_dev_silver" = { ..., "sp:new-service" = "admin" }
```

#### 3. **Easier Auditing**

Want to know who has access to a catalog?
```hcl
# Current: Search through entire file, check each principal's grants
# Proposed: Look at one map entry
catalog_permissions["ctl_dev_silver"]  # Returns all principals + roles
```

Want to know what a principal can access?
```hcl
# Current: Find the principal block, read their grants list
# Proposed: Filter the permission matrix
{ for catalog, principals in catalog_permissions : catalog => principals["group:analysts"] }
```

#### 4. **Role Consistency**
- All "admin" roles have identical privileges (defined once)
- Change admin definition → affects all principals with that role
- No risk of "analyst A has different permissions than analyst B"

#### 5. **Validation & Safety**
```hcl
# Add validation to catch typos
validation {
  condition     = alltrue([for p in values(var.catalog_permissions) : alltrue([for role in values(p) : contains(keys(var.permission_roles), role)])])
  error_message = "All roles must be defined in permission_roles"
}

validation {
  condition     = alltrue([for p in values(var.catalog_permissions) : alltrue([for principal in keys(p) : contains(keys(var.principals), principal)])])
  error_message = "All principals must be defined in principals map"
}
```

---

## Migration Strategy

### Phase 1: Module Enhancement (Week 1)
1. Add new variables (`permission_roles`, `principals`, `catalog_permissions`) to modules
2. Keep old variables (`service_principal_grants`, `group_grants`) for backward compatibility
3. Update module logic to support both patterns
4. Test with simple example workspace

### Phase 2: Pilot Migration (Week 2)
1. Migrate `ctl-dev` workspace to new pattern
2. Run `terraform plan` to verify no changes to actual infrastructure
3. Document any issues or refinements needed
4. Get team review and approval

### Phase 3: Full Migration (Week 3-4)
1. Migrate remaining workspaces (`ctl-external-contractors`, production workspaces)
2. Create migration guide for other teams
3. Update documentation and examples

### Phase 4: Deprecation (Week 5+)
1. Mark old variables as deprecated
2. Remove backward compatibility code after all workspaces migrated
3. Clean up legacy patterns

### Rollback Plan
- Keep both patterns working during migration
- Can revert individual workspace configs without affecting others
- Module changes are additive, so rollback is safe

---

## Open Questions for Team Discussion

1. **Role Names**: Do we want to standardize on `admin`, `read_write`, `read_only`, `etl`? Or different names?

2. **Principal Keys**: Should we use prefixes like `sp:` and `group:` or different convention?

3. **Default Roles**: Should we have a "default" role that applies to all catalogs unless overridden?

4. **Schema Permissions**: Apply same pattern to schemas? (Schema permissions are less common with catalog-level grants)

5. **External Configuration**: Want to move permission matrix to YAML/JSON files for non-Terraform users to edit?

6. **Cross-Environment**: Share role definitions across dev/stage/prod, or allow per-environment customization?

7. **Migration Timeline**: Is 4-5 week timeline acceptable, or need faster/slower rollout?

---

## Example Use Cases

### Use Case 1: Adding a New Catalog

**Current Approach:**
```hcl
# Must update 3+ places
service_principal_grants[0].catalog_grants += [...]  # 4 lines
group_grants[0].catalog_grants += [...]              # 4 lines
group_grants[1].catalog_grants += [...]              # 4 lines
# Total: ~12 lines changed
```

**Proposed Approach:**
```hcl
# Add one map entry
catalog_permissions["ctl_dev_gold"] = {
  "sp:github-actions" = "admin"
  "group:data_eng"    = "admin"
  "group:analysts"    = "read_only"
}
# Total: 1 line changed (plus 3-line map)
```

### Use Case 2: Changing Analyst Permissions

**Current Approach:**
```hcl
# Find every group_grants block with analysts
# Update each catalog_grant individually
# Risk: Miss some entries, create inconsistency
```

**Proposed Approach:**
```hcl
# Option A: Change role definition (affects all)
permission_roles["read_only"].catalog_privileges = ["USE_CATALOG", "SELECT", "DESCRIBE"]

# Option B: Change specific catalog
catalog_permissions["ctl_dev_silver"]["group:analysts"] = "read_write"
```

### Use Case 3: Auditing Access

**Question: "Who has MODIFY access to silver catalog?"**

**Current Approach:**
```bash
# Search through file for silver catalog
# Check each grant's privileges list
# Manual aggregation required
```

**Proposed Approach:**
```hcl
# Look at one map + role definitions
catalog_permissions["ctl_dev_silver"]  
# Returns: {sp:gh-actions = "admin", group:eng = "admin", group:analysts = "read_write"}

# Check roles to see which have MODIFY
permission_roles["admin"].catalog_privileges       # Includes ALL_PRIVILEGES
permission_roles["read_write"].catalog_privileges  # Includes MODIFY
# Answer: github-actions SP, data_eng group, analysts group
```

---

## Recommendation

**Proceed with role-based permission map approach** because:

✅ **Solves the scaling problem**: Linear growth instead of exponential  
✅ **Improves maintainability**: Changes are localized and clear  
✅ **Enhances readability**: Catalog-centric view is more intuitive  
✅ **Reduces errors**: DRY principle, single source of truth for roles  
✅ **Better GitOps**: Cleaner diffs, easier code review  
✅ **Low risk**: Can migrate incrementally with backward compatibility  

**Effort estimate**: 2-4 hours implementation + 1-2 hours per workspace migration  
**Maintenance savings**: 50-80% reduction in configuration effort as environment grows

---

## Next Steps

1. **Team Discussion**: Review this proposal in team meeting
2. **Decide on Conventions**: Finalize role names and principal key format
3. **Proof of Concept**: Implement in `ctl-dev` workspace as pilot
4. **Validate**: Run `terraform plan` to ensure no unintended changes
5. **Iterate**: Refine based on team feedback
6. **Migrate**: Roll out to remaining workspaces
7. **Document**: Update README and create migration guide

---

## Appendix: Complete Working Example

See `examples/role-based-permissions/` directory for full working example with:
- Module implementation
- Sample workspace configuration
- Test cases
- Migration script

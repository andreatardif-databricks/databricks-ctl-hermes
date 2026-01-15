# Multi-Account Spacelift Stacks

This folder contains Spacelift stacks that require access to multiple AWS accounts.

## Why Multi-Account?

Some workspaces need to:
- Deploy resources in one account (primary)
- Read secrets or resources from another account (secondary)
- Have dependencies on other stacks

These stacks are more complex than single-account stacks and don't use the standard `modules/spacelift/stack` module.

## Stacks

| Stack | Primary Account | Secondary Account(s) | Purpose |
|-------|-----------------|---------------------|---------|
| `ctl-stage` | us-staging (092841053073) | ctl-databricks (135624721198) | Deploy staging resources, read Databricks secrets |

## Pattern

Each multi-account stack typically has:

```hcl
# Primary AWS integration (read/write access)
resource "spacelift_aws_integration" "primary" {
  role_arn = var.primary_role_arn
}

resource "spacelift_aws_integration_attachment" "primary" {
  read  = true
  write = true
}

# Secondary AWS integration (cross-account access)
resource "spacelift_aws_integration" "secondary" {
  role_arn = var.secondary_role_arn
}

resource "spacelift_aws_integration_attachment" "secondary" {
  read  = false   # Used for assume-role in terraform code
  write = false
}

# Stack dependencies (if needed)
resource "spacelift_stack_dependency" "depends_on" {
  depends_on_stack_id = var.dependency_stack_id
}
```

## Adding New Multi-Account Stacks

1. Create a new folder under `multi-account/`
2. Copy the pattern from an existing stack
3. Configure both AWS integrations
4. Add any stack dependencies
5. Update this README with the new stack

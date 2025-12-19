# ==============================================================================
# DATABRICKS SECRET SCOPE MODULE
# ==============================================================================
# Creates a Databricks secret scope and populates it with secrets.
# Useful for syncing secrets from AWS Secrets Manager to Databricks.

terraform {
  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.0"
    }
  }
}

# ==============================================================================
# CREATE SECRET SCOPE
# ==============================================================================

resource "databricks_secret_scope" "this" {
  name = var.scope_name

  # Scope is workspace-local by default (not shared across workspaces)
}

# ==============================================================================
# CREATE SECRETS
# ==============================================================================

resource "databricks_secret" "secrets" {
  for_each = var.secrets

  scope        = databricks_secret_scope.this.name
  key          = each.key
  string_value = each.value

  depends_on = [databricks_secret_scope.this]
}

# ==============================================================================
# GRANT ACCESS TO SECRET SCOPE (OPTIONAL)
# ==============================================================================

resource "databricks_secret_acl" "acls" {
  for_each = var.acls

  scope      = databricks_secret_scope.this.name
  principal  = each.key
  permission = each.value

  depends_on = [databricks_secret_scope.this]
}

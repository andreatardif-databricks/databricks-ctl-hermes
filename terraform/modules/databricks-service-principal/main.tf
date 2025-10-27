# ==============================================================================
# DATABRICKS SERVICE PRINCIPAL MODULE
# ==============================================================================
# Creates a Databricks Service Principal with OBO (On-Behalf-Of) token
# for workspace-level authentication in CI/CD pipelines

terraform {
  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.0"
    }
  }
}

# Service Principal
resource "databricks_service_principal" "this" {
  application_id = var.application_id
  display_name   = var.display_name
  active         = true
}

# Add Service Principal to can-use-pat group (required for OBO tokens)
resource "databricks_group_member" "pat_group" {
  count = var.add_to_pat_group ? 1 : 0

  group_id  = data.databricks_group.pat.id
  member_id = databricks_service_principal.this.id
}

# Get the can-use-pat group
data "databricks_group" "pat" {
  display_name = "can-use-pat"
}

# Generate OBO Token for the Service Principal
resource "databricks_obo_token" "this" {
  count = var.create_obo_token ? 1 : 0

  application_id = databricks_service_principal.this.application_id
  comment        = var.obo_token_comment
  lifetime_seconds = var.obo_token_lifetime_seconds

  depends_on = [
    databricks_group_member.pat_group
  ]
}

# Optional workspace permissions
resource "databricks_permissions" "workspace_access" {
  count = var.workspace_access != null ? 1 : 0

  authorization = "workspace"

  dynamic "access_control" {
    for_each = var.workspace_access
    content {
      service_principal_name = databricks_service_principal.this.application_id
      permission_level       = access_control.value
    }
  }
}

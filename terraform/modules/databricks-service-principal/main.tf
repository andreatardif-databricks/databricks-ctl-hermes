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

data "databricks_current_user" "me" {}

locals {
  # Combine user-defined rules with current user rule (if enabled)
  all_access_control_rules = concat(
    var.databricks_access_control_rule_set,
    var.grant_current_user_user_role ? [
      {
        permission = "roles/servicePrincipal.user"
        principals = [data.databricks_current_user.me.acl_principal_id]
      }
    ] : []
  )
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

resource "databricks_access_control_rule_set" "service_principal_rule_set" {
  count = length(local.all_access_control_rules) > 0 ? 1 : 0
  name  = "accounts/${var.databricks_account_id}/servicePrincipals/${databricks_service_principal.this.application_id}/ruleSets/default"

  dynamic "grant_rules" {
    for_each = local.all_access_control_rules
    content {
      principals = grant_rules.value.principals
      role       = grant_rules.value.permission
    }
  }
}

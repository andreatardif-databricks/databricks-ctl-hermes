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
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Service Principal
resource "databricks_service_principal" "this" {
  display_name         = "${var.workspace_name}-${var.service_display_name}"
  allow_cluster_create = var.allow_cluster_create
  active               = true
}

# Add Service Principal to can-use-pat group (required for OBO tokens)
resource "databricks_group_member" "pat_group" {
  count = var.add_to_pat_group ? 1 : 0

  group_id  = data.databricks_group.pat[0].id
  member_id = databricks_service_principal.this.id

  lifecycle {
    create_before_destroy = true
  }
}

# Get the can-use-pat group (workspace-specific with region)
# Only fetch this if we're actually going to add the SP to the group
# Group naming pattern: {workspace_name}-{region}-can-use-pat
data "databricks_group" "pat" {
  count = var.add_to_pat_group ? 1 : 0

  display_name = "${var.workspace_name}-${var.region}-can-use-pat"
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
  count = var.auth_method == "obo" && var.create_obo_token ? 1 : 0

  application_id   = databricks_service_principal.this.application_id
  comment          = var.obo_token_comment
  lifetime_seconds = var.obo_token_lifetime_seconds

  depends_on = [
    databricks_group_member.pat_group
  ]
}

# Store OBO token in AWS Secrets Manager (optional)
resource "aws_secretsmanager_secret_version" "obo_token" {
  count = var.auth_method == "obo" && var.store_token_in_secrets_manager && var.create_obo_token ? 1 : 0

  secret_id     = var.secret_manager_arn_for_sp_token
  secret_string = databricks_obo_token.this[0].token_value
}

# OAuth M2M client secret for the Service Principal
resource "databricks_service_principal_secret" "this" {
  count = var.auth_method == "oauth_m2m" ? 1 : 0

  service_principal_id = databricks_service_principal.this.id
}

# Store OAuth M2M credentials JSON in AWS Secrets Manager (optional).
# Payload shape: {workspace_host, application_id, client_id, client_secret}.
# application_id and client_id are the same value, emitted under both keys
# so consumers can match on whichever field they already expect.
resource "aws_secretsmanager_secret_version" "oauth_m2m" {
  count = var.auth_method == "oauth_m2m" && var.store_token_in_secrets_manager ? 1 : 0

  secret_id = var.secret_manager_arn_for_sp_token
  secret_string = jsonencode({
    workspace_host = var.workspace_host
    application_id = databricks_service_principal.this.application_id
    client_id      = databricks_service_principal.this.application_id
    client_secret  = databricks_service_principal_secret.this[0].secret
  })

  lifecycle {
    precondition {
      condition     = var.workspace_host != ""
      error_message = "workspace_host must be set when auth_method=\"oauth_m2m\" and store_token_in_secrets_manager=true."
    }
  }
}

# Access Control Rules for the Service Principal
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

# Grant this SP permission to use run_as service principals for DAB deployments
# This creates access control rules ON the run_as SPs (not on this SP)
# Keys are stable SP names (e.g. "hermes", "salesforce") so state addresses
# never shift when entries are added or removed.
resource "databricks_access_control_rule_set" "run_as_sp_permissions" {
  for_each = var.run_as_service_principal_ids

  name = "accounts/${var.databricks_account_id}/servicePrincipals/${each.value}/ruleSets/default"

  # All principals that need servicePrincipal.user on this run-as SP are
  # combined here in a single resource. Using separate resources for the
  # same rule set path causes them to overwrite each other (Databricks PUT).
  grant_rules {
    principals = concat(
      [databricks_service_principal.this.acl_principal_id],
      var.run_as_sp_additional_principals
    )
    role = "roles/servicePrincipal.user"
  }
}

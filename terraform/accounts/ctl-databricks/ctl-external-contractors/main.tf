# Trigger rebuild: 2026-02-11T00:00:00Z
# ==============================================================================
# CTL-EXTERNAL-CONTRACTORS GITHUB ACTIONS SERVICE PRINCIPAL

# Rename state key from old UUID-based key (produced when run_as_service_principal_ids
# was a list/toset) to the new stable named key.
moved {
  from = module.github_actions_service_principal.databricks_access_control_rule_set.run_as_sp_permissions["492e838a-370b-475f-938a-a177eb6cdd9f"]
  to   = module.github_actions_service_principal.databricks_access_control_rule_set.run_as_sp_permissions["hermes"]
}
# ==============================================================================
# Creates a Databricks Service Principal with OBO token for GitHub Actions
# in the ctl-external-contractors workspace

locals {
  # Run-as SPs managed by this workspace (future additions are map entries only).
  # Each entry can carry per-SP config while retaining stable state keys.
  run_as_service_principals_to_create = {
    salesforce = {
      service_display_name = "us-east-1-salesforce"
      allow_cluster_create = true
    }
    alchemer = {
      service_display_name = "us-east-1-alchemer"
      allow_cluster_create = true
    }
  }

  # Unified run-as SP application IDs (existing + Terraform-managed).
  run_as_service_principal_application_ids = merge(
    {
      hermes = data.databricks_service_principal.run_as_sp.application_id
    },
    {
      for key, module_ref in module.run_as_service_principals : key => module_ref.application_id
    }
  )
}

module "github_actions_service_principal" {
  source = "../../../modules/databricks/service-principal"

  service_display_name = var.service_display_name
  workspace_name       = var.workspace_name
  region               = var.region
  add_to_pat_group     = var.add_to_pat_group
  create_obo_token     = var.create_obo_token
  obo_token_comment    = var.obo_token_comment

  databricks_access_control_rule_set = [
    {
      permission = "roles/servicePrincipal.user"
      principals = [
        data.databricks_group.v4c.acl_principal_id,
        data.databricks_service_principal.run_as_sp.acl_principal_id
      ]
    }
  ]

  # Grant this SP permission to use the run_as SP for DAB deployments
  # This allows GitHub Actions to deploy Databricks Asset Bundles (DAB) as the run_as service principal
  # The run_as SP owns the deployed resources while this SP orchestrates the deployment
  # Passed as a map so each entry gets a stable state key (name, not index).
  run_as_service_principal_ids = local.run_as_service_principal_application_ids

  # Grant servicePrincipal.user on every run-as SP to the v4c and data-eng groups
  # so members can deploy locally via external_contractors_v4c_local without needing
  # the GitHub Actions SP. Consolidated here to avoid a second rule-set resource
  # overwriting this one.
  run_as_sp_additional_principals = [
    data.databricks_service_principal.github_actions.acl_principal_id,
    data.databricks_group.v4c.acl_principal_id,
    data.databricks_group.data_eng.acl_principal_id,
  ]
}

# Run-as SPs for Salesforce/Alchemer pipelines (accounts layer ownership, no OBO token)
module "run_as_service_principals" {
  for_each = local.run_as_service_principals_to_create

  source = "../../../modules/databricks/service-principal"

  service_display_name         = each.value.service_display_name
  workspace_name               = var.workspace_name
  region                       = var.region
  add_to_pat_group             = false
  create_obo_token             = false
  allow_cluster_create         = each.value.allow_cluster_create
  grant_current_user_user_role = false
}

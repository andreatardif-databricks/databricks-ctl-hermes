# ==============================================================================
# LAKEFLOW CONNECT - SALESFORCE CONNECTION GRANTS
# ==============================================================================
# ctl-dbx-lfc-poc is a SALESFORCE/OAUTH_U2M connection created outside of
# Terraform at the metastore level. The connection module is called with no
# host/user/password so it manages grants only (no databricks_connection
# resource is created).
#
# databricks_grants uses a replace (PUT) API — all principals requiring access
# must appear in grants_list to avoid unintentionally dropping grants.
#
# IMPORTANT: databricks_grants on a foreign_connection is metastore-scoped and
# last-write-wins across workspaces. ctl-dev/lakeflow_connect.tf currently owns
# these grants; coordinate with that stack before applying here to avoid each
# workspace silently overwriting the other's grants. Long-term, consolidate
# ownership in a single stack or migrate to per-workspace grants once the
# Databricks provider supports incremental grant management.

module "ctl_dbx_lfc_poc" {
  source = "../../../modules/databricks/connection"

  providers = {
    databricks = databricks.workspace
  }

  # Existing Salesforce OAUTH_U2M connection — no host/user/password means the
  # module manages grants only without creating a databricks_connection resource.
  name = "ctl-dbx-lfc-poc"

  grants_list = [
    # Workspace admin group that operates pipelines.
    { principal = data.databricks_group.data_eng.display_name, privileges = ["MANAGE", "USE_CONNECTION"] },

    # ctl-stage deploy and run-as service principals.
    { principal = module.github_actions_service_principal.application_id, privileges = ["MANAGE", "USE_CONNECTION"] },
    { principal = local.run_as_service_principal_application_ids["salesforce"], privileges = ["MANAGE", "USE_CONNECTION"] },
  ]

  depends_on = [module.run_as_service_principals, module.github_actions_service_principal]
}

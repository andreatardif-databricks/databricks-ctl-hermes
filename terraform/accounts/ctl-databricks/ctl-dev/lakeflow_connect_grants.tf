# ==============================================================================
# LAKEFLOW CONNECT CONNECTION GRANTS
# ==============================================================================
# Manage Unity Catalog grants for shared Salesforce connection used by Alchemy
# Salesforce pipelines in ctl-dev workspace.
#
# IMPORTANT:
# databricks_grants uses a replace (PUT) API. All required grants for this
# connection must be declared in this resource to avoid unintentionally dropping
# access for other principals.

resource "databricks_grants" "salesforce_connection" {
  connection = "ctl-dbx-lfc-poc"

  # Workspace admin groups that operate pipelines.
  grant {
    principal  = data.databricks_group.data_eng.display_name
    privileges = ["MANAGE", "USE_CONNECTION"]
  }

  # ctl-dev deploy and run-as service principals.
  grant {
    principal  = data.databricks_service_principal.github_actions.application_id
    privileges = ["MANAGE", "USE_CONNECTION"]
  }

  grant {
    principal  = local.run_as_service_principal_application_ids["salesforce"]
    privileges = ["MANAGE", "USE_CONNECTION"]
  }

}

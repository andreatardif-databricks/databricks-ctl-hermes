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
#
# TODO: Once ctl-external-contractors Terraform manages its own grants for this
# connection, remove the external-contractor principals below and keep only
# ctl-dev principals here.

locals {
  # External contractors principal IDs that currently have manual grants on this
  # connection. Included here to prevent them being dropped on apply until
  # ctl-external-contractors manages its own grants for this connection.
  external_contractors_deploy_sp_app_id         = "407850fe-3c66-4a50-9cee-eb87842d4cc1"
  external_contractors_run_as_chimera_app_id    = "492e838a-370b-475f-938a-a177eb6cdd9f"
  external_contractors_run_as_salesforce_app_id = "dece6799-66a3-48af-8051-af2e79434875"
}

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

  # external-contractors deploy and run-as service principals (interim — see TODO above).
  grant {
    principal  = "databricks-ctl-external-contractors-us-east-1-v4c"
    privileges = ["MANAGE", "USE_CONNECTION"]
  }

  grant {
    principal  = local.external_contractors_deploy_sp_app_id
    privileges = ["MANAGE", "USE_CONNECTION"]
  }

  grant {
    principal  = local.external_contractors_run_as_chimera_app_id
    privileges = ["MANAGE", "USE_CONNECTION"]
  }

  grant {
    principal  = local.external_contractors_run_as_salesforce_app_id
    privileges = ["MANAGE", "USE_CONNECTION"]
  }
}

# ==============================================================================
# CTL-DBX-LFC-POC SALESFORCE CONNECTION GRANTS
# ==============================================================================
# ctl-dbx-lfc-poc is a SALESFORCE/OAUTH_U2M connection created outside of Terraform.
# This workspace is the SOLE owner of databricks_grants for this connection because:
#
# 1. databricks_grants uses a PUT (replace-all) API — all principals must appear
#    in ONE grants_list or each apply will wipe the other workspace's grants.
# 2. The v4c group (databricks-ctl-external-contractors-us-east-1-v4c) is
#    workspace-local here and cannot be resolved from the ctl-dev workspace.
# 3. ctl-dev SP UUIDs are hardcoded below since they resolve cross-workspace.
#
# NOTE: The ctl-dev data-eng group is intentionally omitted — it is workspace-local
# to ctl-dev and cannot be resolved from this workspace by name. The SPs below
# provide sufficient access for all operational pipelines.

module "ctl_dbx_lfc_poc" {
  source = "../../../modules/databricks/connection"

  name = "ctl-dbx-lfc-poc"

  grants_list = [
    # v4c principals (resolved by name — workspace-local here).
    { principal = data.databricks_group.v4c.display_name, privileges = ["MANAGE", "USE_CONNECTION"] },
    { principal = local.run_as_service_principal_application_ids["hermes"], privileges = ["MANAGE", "USE_CONNECTION"] },     # v4c chimera run-as SP (492e838a)
    { principal = local.run_as_service_principal_application_ids["salesforce"], privileges = ["MANAGE", "USE_CONNECTION"] }, # v4c salesforce run-as SP (dece6799)
    { principal = "407850fe-3c66-4a50-9cee-eb87842d4cc1", privileges = ["MANAGE", "USE_CONNECTION"] },                       # v4c deploy SP (github-actions)

    # ctl-dev principals — hardcoded UUIDs (group names are workspace-local to ctl-dev).
    { principal = "219242cc-b594-43f4-890c-1ab57a91ccde", privileges = ["MANAGE", "USE_CONNECTION"] }, # ctl-dev SP
    { principal = "b65862f3-146a-4247-80ba-ba2d4f14d5ee", privileges = ["MANAGE", "USE_CONNECTION"] }, # ctl-dev SP
  ]
}

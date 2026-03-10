# ==============================================================================
# CTL-DBX-LFC-POC SALESFORCE CONNECTION GRANTS
# ==============================================================================
# Ownership for ctl-dbx-lfc-poc grants is centralized in
# terraform/accounts/ctl-databricks/ctl-dev/lakeflow_connect.tf.
#
# This workspace no longer manages databricks_grants for ctl-dbx-lfc-poc.
#
# SAFE CUTOFF PROCEDURE (required before applying this stack):
# 1) Ensure ctl-dev has the full principal set for ctl-dbx-lfc-poc grants.
# 2) Remove the legacy grant resource from THIS stack state only:
#    terragrunt state rm 'module.ctl_dbx_lfc_poc.databricks_grants.this["default"]'
# 3) Apply this stack.
#
# NOTE: Do NOT run apply here before the state rm step, otherwise Terraform will
# attempt to destroy the old grants resource and can remove permissions on the
# shared metastore-scoped connection.

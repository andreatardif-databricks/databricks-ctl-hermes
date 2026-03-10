# ==============================================================================
# CTL-DBX-LFC-POC SALESFORCE CONNECTION GRANTS
# ==============================================================================
# Ownership for ctl-dbx-lfc-poc grants is centralized in
# terraform/accounts/ctl-databricks/ctl-dev/lakeflow_connect.tf.
#
# This workspace no longer manages databricks_grants for ctl-dbx-lfc-poc.
#
# SAFE CUTOFF PROCEDURE:
# 1) Ensure ctl-dev has the full principal set for ctl-dbx-lfc-poc grants.
# 2) Apply this stack with the removed block below.
#
# The removed block performs a state-only handoff (`destroy = false`) for the
# old grants resource, avoiding permission revocation on the shared
# metastore-scoped connection.

removed {
  from = module.ctl_dbx_lfc_poc.databricks_grants.this["default"]

  lifecycle {
    destroy = false
  }
}

# ==============================================================================
# LAKEFLOW CONNECT - SALESFORCE CONNECTION GRANTS
# ==============================================================================
# Ownership for ctl-dbx-lfc-poc grants is centralized outside ctl-stage while
# ctl-stage is decoupled from the shared Salesforce connection.
#
# This workspace no longer manages databricks_grants for ctl-dbx-lfc-poc.
#
# SAFE CUTOFF PROCEDURE:
# 1) Ensure the shared connection grants are fully managed by the owning stack.
# 2) Apply this stack with the removed block below.
#
# The removed block performs a state-only handoff (`destroy = false`) for the
# old grants resource, avoiding permission revocation on the shared
# metastore-scoped connection.

removed {
  from = module.ctl_dbx_lfc_poc.databricks_grants.this

  lifecycle {
    destroy = false
  }
}

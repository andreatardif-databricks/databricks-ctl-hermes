# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - STORAGE CREDENTIAL
# ==============================================================================
# Storage credential for reading redpanda-ingest-raw bucket from data-sandbox
# (Managed in ctl-dev workspace, referenced here for shared access)

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - EXTERNAL LOCATION
# ==============================================================================
# External location for redpanda-ingest-raw bucket
# (Managed in ctl-dev workspace, referenced here for shared access)

# Grant READ FILES permission on the shared external location to the service principal
resource "databricks_grants" "redpanda_external_location_read" {
  external_location = data.databricks_external_location.cross_account_redpanda.id
  grant {
    principal  = data.databricks_service_principal.run_as_sp.application_id
    privileges = ["READ FILES"]
  }
}

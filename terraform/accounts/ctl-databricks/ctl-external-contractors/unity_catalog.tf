# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - STORAGE CREDENTIAL
# ==============================================================================
# Storage credential for reading redpanda-ingest-raw bucket from data-sandbox

module "redpanda_storage_credential" {
  source = "../../../modules/databricks/storage-credential"

  name    = "redpanda-data-sandbox-read"
  comment = "Cross-account read access to redpanda-ingest-raw bucket in data-sandbox (851725615284)"

  # Reference the SAME IAM role from shared infrastructure (shared across workspaces)
  role_arn = data.terraform_remote_state.shared_infrastructure.outputs.uc_storage_credential_redpanda_role_arn

  # Set ownership to the contractors group for this workspace
  owner = data.databricks_group.data_eng.display_name

  # Prevent accidental deletion
  force_destroy = false

  # Grant permissions
  grants = {
    (data.databricks_group.data_eng.display_name)                = ["CREATE_EXTERNAL_LOCATION"]
    (data.databricks_service_principal.run_as_sp.application_id) = ["READ_FILES"]
  }
}

# ==============================================================================
# CROSS-ACCOUNT S3 ACCESS - EXTERNAL LOCATION
# ==============================================================================
# External location for redpanda-ingest-raw bucket

module "redpanda_external_location" {
  source = "../../../modules/databricks/external-location"

  name            = "redpanda-ingest-raw"
  url             = "s3://redpanda-ingest-raw/"
  credential_name = module.redpanda_storage_credential.name
  comment         = "Redpanda data ingestion from data-sandbox account - serverless accessible"

  # Set ownership to the contractors group for this workspace
  owner = data.databricks_group.data_eng.display_name

  # Prevent accidental deletion
  force_destroy = false

  # Skip validation since this is read-only access (role lacks s3:PutObject permission)
  skip_validation = true

  # Grant permissions
  grants = {
    (data.databricks_group.data_eng.display_name)                = ["READ_FILES", "BROWSE"]
    (data.databricks_service_principal.run_as_sp.application_id) = ["READ_FILES", "BROWSE"]
  }

  depends_on = [module.redpanda_storage_credential]
}

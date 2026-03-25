project              = "hermes"
service_display_name = "hermes-development"
workspace_name       = "ctl-dev"
region               = "us-east-1"
add_to_pat_group     = true
create_obo_token     = true
obo_token_comment    = "GitHub Actions deployment token for ctl-dev"

# Common tags
common_tags = {
  Project     = "hermes"
  Environment = "ctl-dev"
  ManagedBy   = "terraform"
}

# Catalog configuration - from Wakanda workspace-vars.yaml
workspace_id                      = "1009395516204818"
metastore_id                      = "898aaadd-cf61-4abd-94f5-d7174d6851d0"
external_contractors_workspace_id = "3962263658962859"

redpanda_s3_environment = "preprod"

# Lakeflow Connect - chimera-dev database credentials (preprod account: 533267194638)
chimera_dev_secret_arn = "arn:aws:secretsmanager:us-east-1:533267194638:secret:chimera-dev/db-user/databricks_cdc_ro-RhmEtE"

# Datadog API key (ctl-databricks account: 135624721198)
datadog_api_key_secret_arn = "arn:aws:secretsmanager:us-east-1:135624721198:secret:datadog/databricks-integrations-api-key-4AYKu2"

# Field-level encryption: enable Chimera KMS service credential
# Set to true AFTER shared-infrastructure has been redeployed so the
# uc_service_credential_chimera_kms_role_arn output exists in remote state.
# See: unity_catalog.tf module "chimera_kms_service_credential"
enable_chimera_kms_credential = false

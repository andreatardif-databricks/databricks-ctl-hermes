project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"
workspace    = "ctl-dev"

common_tags = {
  Project             = "hermes"
  Environment         = "preprod"
  Region              = "us-east-1"
  DatabricksWorkspace = "ctl-dev"
  ManagedBy           = "terraform"
  Component           = "redpanda-alchemer-pipeline"
  Purpose             = "alchemer-api-to-s3"
}

# ------------------------------------------------------------------------------
# S3 Configuration
# ------------------------------------------------------------------------------
redpanda_s3_bucket      = "hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw"
redpanda_s3_path_prefix = "ctl-dev-cdc/"

# ------------------------------------------------------------------------------
# Redpanda Secret Names
# ------------------------------------------------------------------------------
redpanda_s3_access_key_id_secret_name     = "AWS_ACCESS_KEY_ID_CTL_DEV"
redpanda_s3_secret_access_key_secret_name = "AWS_SECRET_ACCESS_KEY_CTL_DEV"
alchemer_api_key_id_secret_name           = "ALCHEMER_API_KEY_ID"
alchemer_api_key_secret_secret_name       = "ALCHEMER_API_KEY_SECRET"

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_name   = "hermes-preprod-us-east-1-ctl-dev-alchemer-pipeline"
redpanda_pipeline_state  = "running"
redpanda_pipeline_memory = "2Gi"
redpanda_pipeline_cpu    = "1000m"
redpanda_allow_deletion  = true

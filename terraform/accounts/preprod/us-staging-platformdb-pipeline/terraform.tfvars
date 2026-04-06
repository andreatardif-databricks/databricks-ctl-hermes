# ==============================================================================
# PROJECT CONFIGURATION
# DATA-2026: S3 output setup for us-staging Platform DB CDC pipeline
# ==============================================================================

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"
workspace    = "us-staging-platformdb"

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project     = "hermes"
  Environment = "preprod"
  Region      = "us-east-1"
  ManagedBy   = "terraform"
  Component   = "redpanda-cdc-pipeline"
  Purpose     = "us-staging-platformdb-cdc-to-s3"
}

# ------------------------------------------------------------------------------
# MySQL Source Configuration
# ------------------------------------------------------------------------------
mysql_database = "ctl"

# Tables will be populated in Step 6 when pipeline config is added.
mysql_tables = []

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
redpanda_s3_bucket      = "hermes-preprod-us-east-1-us-staging-platformdb-redpanda-ingest-raw"
redpanda_s3_path_prefix = "us-staging-cdc/platformdb/"

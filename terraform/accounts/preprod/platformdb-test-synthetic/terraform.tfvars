# ==============================================================================
# PROJECT CONFIGURATION
# Synthetic data pipeline: Redpanda generates and writes data to platformdb-test
# ==============================================================================

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project     = "hermes"
  Environment = "preprod"
  Region      = "us-east-1"
  ManagedBy   = "terraform"
  Component   = "redpanda-synthetic-pipeline"
  Purpose     = "platformdb-synthetic-data"
}

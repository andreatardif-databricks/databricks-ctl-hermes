# ==============================================================================
# PROJECT CONFIGURATION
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
  ManagedBy   = "terraform"
  Component   = "redpanda-cdc"
  Purpose     = "chimera-cdc-to-s3"
}

# ==============================================================================
# REDPANDA CLOUD CONFIGURATION
# ==============================================================================
# Note: API credentials are read from AWS Secrets Manager secret:
# "redpanda/cloud/api-credentials" (REDPANDA_CLIENT_ID, REDPANDA_CLIENT_SECRET)

redpanda_resource_group_name = "chimera-cdc-preprod-rg"
redpanda_network_name        = "chimera-cdc-preprod-network"
redpanda_cluster_name        = "ctl-chimera-preprod-cluster"
redpanda_throughput_tier     = "tier-2-aws-v3-arm"
redpanda_cidr_block          = "10.60.0.0/20"

# AWS Zone IDs (not AZ names) - use1-az1=us-east-1a, use1-az2=us-east-1b, use1-az4=us-east-1c
redpanda_zones          = ["use1-az1", "use1-az2", "use1-az4"]
redpanda_version        = "25.3"
redpanda_allow_deletion = true # Temporarily enabled to allow destroy/recreate (tags + version force replacement)
